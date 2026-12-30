/// The public entry point: [Sky].
library;

import 'package:http/http.dart' as http;

import 'cache/sky_cache.dart';
import 'errors.dart';
import 'models/moon_day.dart';
import 'models/sky_location.dart';
import 'models/sky_position.dart';
import 'models/sky_report.dart';
import 'models/sun_day.dart';
import 'models/weather.dart';
import 'moon/lunar_position.dart';
import 'moon/moon_calculator.dart';
import 'nws/nws_client.dart';
import 'nws/nws_parsers.dart';
import 'sun/solar_position.dart';
import 'sun/sun_calculator.dart';
import 'time/time_zones.dart';

/// Combined sun, moon and weather data for a location.
///
/// One instance can serve many locations; it holds no per-location state
/// beyond the cache. Call [close] when done if you did not supply your
/// own [http.Client].
class Sky {
  /// Creates a [Sky].
  ///
  /// [userAgent] is required by NWS, which returns 403 to callers that do
  /// not identify themselves. Use something that names your application
  /// and gives them a way to reach you, e.g.
  /// `'myapp-mobile/1.0 (contact@example.gov)'`. Throws [ArgumentError]
  /// if it is blank.
  Sky({
    required String userAgent,
    http.Client? httpClient,
    SkyCache? cache,
    DateTime Function()? clock,
    Uri? baseUri,
    Duration timeout = kRequestTimeout,
    Duration retryDelay = const Duration(milliseconds: 600),
  })  : _clock = clock ?? (() => DateTime.now().toUtc()),
        _client = NwsClient(
          userAgent: userAgent,
          httpClient: httpClient,
          cache: cache ?? SkyCache.memory(),
          clock: clock ?? (() => DateTime.now().toUtc()),
          baseUri: baseUri,
          timeout: timeout,
          retryDelay: retryDelay,
        );

  /// Creates a [Sky] around an existing [NwsClient]. Mainly for tests.
  Sky.withClient(NwsClient client, {DateTime Function()? clock})
      : _client = client,
        _clock = clock ?? (() => DateTime.now().toUtc());

  final NwsClient _client;
  final DateTime Function() _clock;

  /// The underlying NWS client, sharing this instance's cache and HTTP
  /// client. Use it for calls [Sky] does not wrap, such as
  /// `NwsClient.zone`.
  NwsClient get client => _client;

  /// Produces a full report for [location].
  ///
  /// The sun and moon are always populated. The weather half degrades on
  /// its own: a failing forecast does not suppress the alerts, and a point
  /// outside NWS coverage still gets sun and moon data.
  ///
  /// [date] overrides the local day the sun and moon are computed for; it
  /// defaults to today at the location.
  Future<SkyReport> report(SkyLocation location, {DateTime? date}) async {
    final now = _clock().toUtc();

    PointsData? points;
    SkyError? pointsError;
    var pointsFromCache = false;
    try {
      final fetched = await _client.points(location);
      points = fetched.value;
      pointsFromCache = fetched.fromCache;
    } on SkyError catch (error) {
      pointsError = error;
    }

    final zone = resolveTimeZone(
      lat: location.lat,
      lon: location.lon,
      nwsTimeZone: points?.timeZone,
    );
    final resolved = SkyLocation(
      lat: location.lat,
      lon: location.lon,
      name: location.name ?? points?.city,
      timeZone: zone,
    );

    final day = date ?? localDateOf(now, zone);
    final sun = _sunFor(resolved, zone, day);
    final moon = _moonFor(resolved, zone, day, now);

    final weather = points == null
        ? WeatherResult.unavailable(
            fetchedAt: now,
            error: pointsError ?? const OutOfCoverageError(),
          )
        : await _weather(resolved, points, now, pointsFromCache);

    return SkyReport(
      location: resolved,
      sun: sun,
      moon: moon,
      weather: weather,
      generatedAt: now,
    );
  }

  /// Computes sun data for [location] on [date]. Synchronous and offline.
  ///
  /// [date] is interpreted as a local calendar date at the location, and
  /// defaults to today there. If [location] has no `timeZone` yet, one is
  /// derived from its coordinates, since asking NWS would make this
  /// asynchronous for no gain — the sun does not need the network.
  SunDay sunFor(SkyLocation location, [DateTime? date]) {
    final zone = location.timeZone ??
        resolveTimeZone(lat: location.lat, lon: location.lon);
    final day = date ?? localDateOf(_clock().toUtc(), zone);
    return _sunFor(location, zone, day);
  }

  /// Computes moon data for [location] on [date]. Synchronous and offline.
  ///
  /// [date] is interpreted as for [sunFor]. The phase and illumination are
  /// for right now when that date is today at the location, and for local
  /// noon otherwise; `MoonDay.instant` says which moment was used.
  MoonDay moonFor(SkyLocation location, [DateTime? date]) {
    final zone = location.timeZone ??
        resolveTimeZone(lat: location.lat, lon: location.lon);
    final now = _clock().toUtc();
    return _moonFor(location, zone, date ?? localDateOf(now, zone), now);
  }

  /// Where the sun is in the sky at [location]. Synchronous and offline.
  ///
  /// [instant] defaults to now. Unlike the date passed to [sunFor], it is a
  /// real point in time.
  SkyPosition sunPositionAt(SkyLocation location, [DateTime? instant]) =>
      SolarPosition(latitude: location.lat, longitude: location.lon)
          .positionAt(instant ?? _clock());

  /// Where the moon is in the sky at [location]. Synchronous and offline.
  ///
  /// [instant] defaults to now. Unlike the date passed to [moonFor], it is
  /// a real point in time.
  SkyPosition moonPositionAt(SkyLocation location, [DateTime? instant]) =>
      LunarPosition(latitude: location.lat, longitude: location.lon)
          .positionAt(instant ?? _clock());

  /// Fetches weather for [location] without computing sun or moon data.
  Future<WeatherResult> weatherFor(SkyLocation location) async {
    final now = _clock().toUtc();
    try {
      final fetched = await _client.points(location);
      return await _weather(location, fetched.value, now, fetched.fromCache);
    } on SkyError catch (error) {
      return WeatherResult.unavailable(fetchedAt: now, error: error);
    }
  }

  /// Fetches every active alert for a state or marine area, e.g. `AK`.
  ///
  /// Like [weatherFor], this never throws for a network or parse
  /// failure: the result is `fresh`, `stale` or `unavailable` with a
  /// reason, and only `alerts` is populated. A malformed [area] is a
  /// programming error and throws [ArgumentError]. Filtering works as in
  /// [parseAlerts].
  Future<WeatherResult> alertsForArea(
    String area, {
    bool includeNonActual = false,
    bool includeCancels = false,
  }) async {
    final now = _clock().toUtc();
    try {
      final fetched = await _client.alertsForArea(
        area,
        includeNonActual: includeNonActual,
        includeCancels: includeCancels,
      );
      return WeatherResult(
        status: fetched.fromCache ? WeatherStatus.stale : WeatherStatus.fresh,
        fetchedAt: fetched.retrievedAt,
        alerts: fetched.value,
      );
    } on SkyError catch (error) {
      return WeatherResult.unavailable(fetchedAt: now, error: error);
    }
  }

  /// Releases the underlying HTTP client.
  void close() => _client.close();

  // --- internals -----------------------------------------------------

  SunDay _sunFor(SkyLocation location, String zone, DateTime date) =>
      SunCalculator(location: location, zone: zone).forDate(date);

  MoonDay _moonFor(
    SkyLocation location,
    String zone,
    DateTime date,
    DateTime now,
  ) =>
      MoonCalculator(location: location, zone: zone).forDate(date, now: now);

  /// Runs the four independent weather calls concurrently and assembles
  /// whatever came back.
  Future<WeatherResult> _weather(
    SkyLocation location,
    PointsData points,
    DateTime now,
    bool pointsFromCache,
  ) async {
    final key = location.coordinateKey;

    // Started before any await so all four are genuinely in flight at
    // once; /points has already resolved, which is what they depend on.
    final dailyFuture =
        _attempt(() => _forecast(points.forecastUrl, 'daily:$key'));
    final hourlyFuture =
        _attempt(() => _forecast(points.forecastHourlyUrl, 'hourly:$key'));
    final observationFuture = _attempt(() => _observation(points, key));
    final alertsFuture = _attempt(() => _client.alerts(location));

    final daily = await dailyFuture;
    final hourly = await hourlyFuture;
    final observation = await observationFuture;
    final alerts = await alertsFuture;

    final attempts = <_Attempt<Object?>>[daily, hourly, observation, alerts];
    final failures = attempts
        .map((_Attempt<Object?> a) => a.error)
        .whereType<SkyError>()
        .toList(growable: false);

    // Every sub-request failed, so there is nothing to show. Report the
    // reasons rather than an empty-looking success.
    if (failures.length == attempts.length) {
      return WeatherResult.unavailable(
        fetchedAt: now,
        error: failures.length == 1
            ? failures.single
            : PartialFailureError(failures),
      );
    }

    final fromCache =
        pointsFromCache || attempts.any((_Attempt<Object?> a) => a.fromCache);

    return WeatherResult(
      status: fromCache ? WeatherStatus.stale : WeatherStatus.fresh,
      // The oldest successful payload, so the timestamp does not overstate
      // how current the bundle as a whole is.
      fetchedAt: _oldestRetrieval(attempts) ?? now,
      current: observation.value,
      hourly: hourly.value ?? const <ForecastPeriod>[],
      daily: daily.value ?? const <ForecastPeriod>[],
      alerts: alerts.value ?? const <WeatherAlert>[],
      error: failures.isEmpty
          ? null
          : (failures.length == 1
              ? failures.single
              : PartialFailureError(failures)),
    );
  }

  Future<Timestamped<List<ForecastPeriod>>> _forecast(
    String? url,
    String cacheKey,
  ) {
    if (url == null) {
      throw const OutOfCoverageError('no forecast URL for this gridpoint');
    }
    return _client.forecast(url, cacheKey: cacheKey);
  }

  Future<Timestamped<CurrentConditions?>> _observation(
    PointsData points,
    String key,
  ) async {
    final url = points.observationStationsUrl;
    if (url == null) {
      throw const OutOfCoverageError('no station list for this gridpoint');
    }
    final stations = await _client.stationIds(url, cacheKey: 'stations:$key');
    final observation = await _client.latestObservation(stations.value);
    return Timestamped<CurrentConditions?>(
      observation.value,
      retrievedAt: observation.retrievedAt,
      // The station list itself can be a stale replay, which makes the
      // observation downstream of stale data even when it was fresh.
      fromCache: observation.fromCache || stations.fromCache,
    );
  }

  static DateTime? _oldestRetrieval(List<_Attempt<Object?>> attempts) {
    DateTime? oldest;
    for (final attempt in attempts) {
      final at = attempt.retrievedAt;
      if (at == null) continue;
      if (oldest == null || at.isBefore(oldest)) oldest = at;
    }
    return oldest;
  }

  static Future<_Attempt<T>> _attempt<T>(
    Future<Timestamped<T>> Function() run,
  ) async {
    try {
      final result = await run();
      return _Attempt<T>(
        value: result.value,
        retrievedAt: result.retrievedAt,
        fromCache: result.fromCache,
      );
    } on SkyError catch (error) {
      return _Attempt<T>(error: error);
    }
  }
}

/// One sub-request's outcome: a value or a reason, never both.
class _Attempt<T> {
  const _Attempt({
    this.value,
    this.error,
    this.retrievedAt,
    this.fromCache = false,
  });

  final T? value;
  final SkyError? error;
  final DateTime? retrievedAt;
  final bool fromCache;
}
