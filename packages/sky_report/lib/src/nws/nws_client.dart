/// HTTP client for `api.weather.gov`.
///
/// Exported so tests can drive it directly, but the supported entry point
/// for applications is `Sky`.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../cache/sky_cache.dart';
import '../errors.dart';
import '../models/sky_location.dart';
import '../models/weather.dart';
import '../models/zone.dart';
import 'nws_parsers.dart';

/// Default base URI for the NWS API.
final Uri kNwsBaseUri = Uri.parse('https://api.weather.gov');

/// How long `/points` data stays fresh. Gridpoint assignments effectively
/// never move.
const Duration kPointsTtl = Duration(days: 7);

/// How long a gridpoint forecast stays fresh.
const Duration kForecastTtl = Duration(minutes: 30);

/// How long a station observation stays fresh. Most stations report
/// hourly; some ASOS sites report every 20 minutes.
const Duration kObservationTtl = Duration(minutes: 10);

/// How long active alerts stay fresh. Short, because an alert appearing
/// late is the failure that matters.
const Duration kAlertsTtl = Duration(minutes: 5);

/// How long a zone (name and outline) stays fresh. Zone boundaries change
/// a few times a year at most, so this matches [kPointsTtl].
const Duration kZoneTtl = Duration(days: 7);

/// Zone types `GET /zones/{type}/{zoneId}` accepts.
const Set<String> kNwsZoneTypes = <String>{
  'land',
  'marine',
  'forecast',
  'public',
  'coastal',
  'offshore',
  'fire',
  'county',
};

/// Per-request timeout.
const Duration kRequestTimeout = Duration(seconds: 10);

/// An observation older than this is treated as not worth showing, and
/// the next station is tried.
const Duration kMaxObservationAge = Duration(hours: 2);

/// How many stations to try before giving up on a current observation.
const int kMaxStationAttempts = 3;

/// The outcome of a cached fetch.
class NwsPayload {
  /// Creates an [NwsPayload].
  const NwsPayload({
    required this.body,
    required this.retrievedAt,
    required this.fromCache,
  });

  /// Decoded JSON body.
  final Map<String, dynamic> body;

  /// When this body was retrieved from NWS, in UTC. For a cached payload
  /// this is the original fetch time, not the cache read time.
  final DateTime retrievedAt;

  /// Whether this came from the cache after a network failure.
  final bool fromCache;
}

extension _Parse on NwsPayload {
  /// Parses [body], keeping provenance.
  Timestamped<T> parsed<T>(T Function(Map<String, dynamic>) parse) =>
      Timestamped<T>(
        parse(body),
        retrievedAt: retrievedAt,
        fromCache: fromCache,
      );
}

/// A parsed value together with the provenance of the bytes it came from.
///
/// The caller needs provenance to decide between `WeatherStatus.fresh`
/// and `WeatherStatus.stale`, and that decision cannot be made from the
/// parsed value alone.
class Timestamped<T> {
  /// Creates a [Timestamped].
  const Timestamped(
    this.value, {
    required this.retrievedAt,
    required this.fromCache,
  });

  /// The parsed value.
  final T value;

  /// When the underlying payload was retrieved from NWS, in UTC.
  final DateTime retrievedAt;

  /// Whether the payload was replayed from cache after a failure.
  final bool fromCache;

  /// Maps the value, preserving provenance.
  Timestamped<R> map<R>(R Function(T) transform) => Timestamped<R>(
        transform(value),
        retrievedAt: retrievedAt,
        fromCache: fromCache,
      );
}

/// Thin, injectable client over the handful of NWS endpoints we need.
class NwsClient {
  /// Creates an [NwsClient].
  ///
  /// [userAgent] is required by NWS and must be non-empty; they return
  /// 403 to anonymous callers. Throws [ArgumentError] if it is blank.
  NwsClient({
    required String userAgent,
    http.Client? httpClient,
    SkyCache? cache,
    DateTime Function()? clock,
    Uri? baseUri,
    this.timeout = kRequestTimeout,
    this.retryDelay = const Duration(milliseconds: 600),
  })  : _userAgent = _requireUserAgent(userAgent),
        _http = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null,
        _cache = cache ?? SkyCache.memory(),
        _clock = clock ?? (() => DateTime.now().toUtc()),
        _baseUri = baseUri ?? kNwsBaseUri;

  final String _userAgent;
  final http.Client _http;
  final bool _ownsHttpClient;
  final SkyCache _cache;
  final DateTime Function() _clock;
  final Uri _baseUri;

  /// Per-request timeout.
  final Duration timeout;

  /// Delay before the single permitted retry.
  final Duration retryDelay;

  static String _requireUserAgent(String value) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(
        value,
        'userAgent',
        'NWS requires a User-Agent identifying your application and a '
            'contact address, e.g. "myapp/1.0 (contact@example.gov)"',
      );
    }
    return value.trim();
  }

  /// Fetches `/points/{lat},{lon}`.
  ///
  /// Throws [OutOfCoverageError] both for the documented 404 and for the
  /// 200-with-null-grid response that American Samoa actually returns.
  Future<Timestamped<PointsData>> points(SkyLocation location) async {
    final payload = await _getJson(
      _baseUri.resolve('/points/${location.coordinateKey}'),
      cacheKey: 'points:${location.coordinateKey}',
      freshFor: kPointsTtl,
      endpoint: '/points',
      notFoundMeansOutOfCoverage: true,
    );
    final data = parsePoints(payload.body);
    if (!data.hasGrid) {
      throw const OutOfCoverageError(
        'api.weather.gov returned no forecast grid for this point',
      );
    }
    return Timestamped<PointsData>(
      data,
      retrievedAt: payload.retrievedAt,
      fromCache: payload.fromCache,
    );
  }

  /// Fetches a forecast or hourly forecast from an absolute NWS [url].
  Future<Timestamped<List<ForecastPeriod>>> forecast(
    String url, {
    required String cacheKey,
  }) async {
    final payload = await _getJson(
      Uri.parse(url),
      cacheKey: cacheKey,
      freshFor: kForecastTtl,
      endpoint: '/gridpoints/forecast',
    );
    return Timestamped<List<ForecastPeriod>>(
      parseForecastPeriods(payload.body),
      retrievedAt: payload.retrievedAt,
      fromCache: payload.fromCache,
    );
  }

  /// Fetches active alerts for a point.
  ///
  /// Tests, exercises and cancellations are dropped unless asked for; see
  /// [parseAlerts].
  Future<Timestamped<List<WeatherAlert>>> alerts(
    SkyLocation location, {
    bool includeNonActual = false,
    bool includeCancels = false,
  }) async {
    final payload = await _getJson(
      _baseUri.resolve('/alerts/active').replace(
        queryParameters: <String, String>{'point': location.coordinateKey},
      ),
      cacheKey: 'alerts:${location.coordinateKey}',
      freshFor: kAlertsTtl,
      endpoint: '/alerts/active',
    );
    return payload.parsed((Map<String, dynamic> body) => parseAlerts(
          body,
          includeNonActual: includeNonActual,
          includeCancels: includeCancels,
        ));
  }

  /// Fetches every active alert for a state or marine area, e.g. `AK`.
  ///
  /// [area] is a two-letter state, territory or marine area code, and is
  /// upper-cased; anything else throws [ArgumentError]. Cached under
  /// `alerts:area:{AREA}` for [kAlertsTtl]. Filtering works as in
  /// [alerts].
  Future<Timestamped<List<WeatherAlert>>> alertsForArea(
    String area, {
    bool includeNonActual = false,
    bool includeCancels = false,
  }) async {
    final code = area.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{2}$').hasMatch(code)) {
      throw ArgumentError.value(
          area, 'area', 'expected a two-letter state or marine area code');
    }
    final payload = await _getJson(
      _baseUri.resolve('/alerts/active').replace(
        queryParameters: <String, String>{'area': code},
      ),
      cacheKey: 'alerts:area:$code',
      freshFor: kAlertsTtl,
      endpoint: '/alerts/active',
    );
    return payload.parsed((Map<String, dynamic> body) => parseAlerts(
          body,
          includeNonActual: includeNonActual,
          includeCancels: includeCancels,
        ));
  }

  /// Fetches a zone's name and outline from `/zones/{type}/{zoneId}`.
  ///
  /// [type] defaults to `forecast`, the type of the zones alerts list in
  /// `affectedZones`; use `county` for an id like `AKC090`. Pass
  /// `alert.affectedZones[i].type` to follow an alert's own reference.
  /// Throws [ArgumentError] for an id that is not of the form `AKZ795`
  /// or a type NWS does not serve. Cached under `zone:{type}:{id}` for
  /// [kZoneTtl].
  Future<Timestamped<NwsZone>> zone(
    String zoneId, {
    String type = 'forecast',
  }) async {
    final id = zoneId.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{2}[CZ]\d{3}$').hasMatch(id)) {
      throw ArgumentError.value(
          zoneId, 'zoneId', 'expected a UGC zone id such as AKZ795');
    }
    if (!kNwsZoneTypes.contains(type)) {
      throw ArgumentError.value(
          type, 'type', 'expected one of ${kNwsZoneTypes.join(', ')}');
    }
    final payload = await _getJson(
      _baseUri.resolve('/zones/$type/$id'),
      cacheKey: 'zone:$type:$id',
      freshFor: kZoneTtl,
      endpoint: '/zones',
    );
    return payload
        .parsed((Map<String, dynamic> body) => parseZone(body, type: type));
  }

  /// Fetches the station list for a gridpoint.
  Future<Timestamped<List<String>>> stationIds(
    String url, {
    required String cacheKey,
  }) async {
    final payload = await _getJson(
      Uri.parse(url),
      cacheKey: cacheKey,
      // Station lists change about as often as gridpoints do, so they ride
      // along with the /points TTL as the spec intends.
      freshFor: kPointsTtl,
      endpoint: '/gridpoints/stations',
    );
    return Timestamped<List<String>>(
      parseStationIds(payload.body),
      retrievedAt: payload.retrievedAt,
      fromCache: payload.fromCache,
    );
  }

  /// Fetches the latest usable observation, walking down the station list.
  ///
  /// Skips any observation that is older than [kMaxObservationAge] or has
  /// no temperature, trying at most [kMaxStationAttempts] stations. A
  /// station whose request fails outright is also skipped. Returns null
  /// when no station yielded anything usable.
  Future<Timestamped<CurrentConditions?>> latestObservation(
    List<String> stations,
  ) async {
    final now = _clock().toUtc();
    Timestamped<CurrentConditions?>? fallback;
    SkyError? lastError;
    var reachedAStation = false;

    for (final station in stations.take(kMaxStationAttempts)) {
      try {
        final payload = await _getJson(
          _baseUri.resolve('/stations/$station/observations/latest'),
          cacheKey: 'obs:$station',
          freshFor: kObservationTtl,
          endpoint: '/stations/observations/latest',
        );
        reachedAStation = true;
        final observation = parseObservation(payload.body);
        if (observation == null) continue;

        final result = Timestamped<CurrentConditions?>(
          observation,
          retrievedAt: payload.retrievedAt,
          fromCache: payload.fromCache,
        );

        // A null temperature or a reading more than two hours old is not
        // worth showing as "current"; move to the next station.
        if (observation.hasTemperature &&
            observation.ageAt(now) <= kMaxObservationAge) {
          return result;
        }

        // Keep the first readable-but-imperfect observation as a floor, so
        // a run of stale stations still beats showing nothing at all.
        if (fallback == null && observation.hasTemperature) {
          fallback = result;
        }
      } on SkyError catch (error) {
        lastError = error;
        continue;
      }
    }

    if (fallback != null) return fallback;

    // Only report a failure if we never got a usable response at all. A
    // station that answered with a null temperature is missing data, not
    // a broken request, and reporting it as an error would hide the fact
    // that the station list itself was fine.
    if (lastError != null && !reachedAStation) throw lastError;

    return Timestamped<CurrentConditions?>(
      null,
      retrievedAt: now,
      fromCache: false,
    );
  }

  /// Closes the underlying HTTP client, if this instance created it.
  void close() {
    if (_ownsHttpClient) _http.close();
  }

  // --- transport -----------------------------------------------------

  /// Performs a cached, retried, timed-out GET returning decoded JSON.
  ///
  /// Order of preference: a fresh cache entry, then the network, then a
  /// stale cache entry up to [kMaxStaleAge] old. Only if all three fail
  /// does this throw.
  Future<NwsPayload> _getJson(
    Uri uri, {
    required String cacheKey,
    required Duration freshFor,
    required String endpoint,
    bool notFoundMeansOutOfCoverage = false,
  }) async {
    final now = _clock().toUtc();

    final cached = await _readCache(cacheKey);
    if (cached != null && cached.isFresh(now)) {
      return NwsPayload(
        body: cached.payload,
        retrievedAt: cached.storedAt,
        fromCache: false,
      );
    }

    try {
      final response = await _send(uri, endpoint);
      final body = _decode(response.body, endpoint);
      final retrievedAt = _clock().toUtc();
      await _writeCache(
        cacheKey,
        body,
        retrievedAt,
        _effectiveTtl(response.headers, freshFor),
      );
      return NwsPayload(
        body: body,
        retrievedAt: retrievedAt,
        fromCache: false,
      );
    } on SkyError catch (error) {
      // 404 on /points is a definitive answer, not a transient failure, so
      // replaying a cached body for it would be wrong.
      if (notFoundMeansOutOfCoverage &&
          error is HttpStatusError &&
          error.statusCode == 404) {
        throw const OutOfCoverageError();
      }
      if (cached != null && !cached.isExpired(now)) {
        return NwsPayload(
          body: cached.payload,
          retrievedAt: cached.storedAt,
          fromCache: true,
        );
      }
      rethrow;
    }
  }

  /// Sends the request, retrying once on 5xx or a transport failure.
  ///
  /// 4xx is never retried: the request itself is the problem and sending
  /// it again just spends someone's rate limit.
  Future<http.Response> _send(Uri uri, String endpoint) async {
    SkyError? lastError;

    for (var attempt = 0; attempt < 2; attempt++) {
      if (attempt > 0) await Future<void>.delayed(retryDelay);

      try {
        final response = await _http.get(uri, headers: <String, String>{
          'User-Agent': _userAgent,
          'Accept': 'application/geo+json',
        }).timeout(timeout);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          return response;
        }
        final error = HttpStatusError(response.statusCode, endpoint);
        if (response.statusCode < 500) throw error;
        lastError = error;
      } on TimeoutException {
        lastError = TimeoutError(endpoint, timeout);
      } on http.ClientException catch (e) {
        lastError = NetworkError(e.message);
      }
    }

    throw lastError ?? NetworkError('request to $endpoint failed');
  }

  Map<String, dynamic> _decode(String body, String endpoint) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw ParseError('$endpoint returned ${decoded.runtimeType}, '
            'expected a JSON object');
      }
      return decoded;
    } on FormatException catch (e) {
      throw ParseError('$endpoint returned invalid JSON: ${e.message}');
    }
  }

  /// Honours `Cache-Control: max-age` or `Expires` when either is shorter
  /// than our own TTL. We never extend past our own value.
  Duration _effectiveTtl(Map<String, String> headers, Duration fallback) {
    final cacheControl = headers['cache-control'];
    if (cacheControl != null) {
      final match =
          RegExp(r'max-age\s*=\s*(\d+)').firstMatch(cacheControl.toLowerCase());
      final seconds = int.tryParse(match?.group(1) ?? '');
      if (seconds != null) {
        final fromHeader = Duration(seconds: seconds);
        if (fromHeader < fallback) return fromHeader;
      }
    }

    final expires = headers['expires'];
    if (expires != null) {
      final parsed = _parseHttpDate(expires);
      if (parsed != null) {
        final fromHeader = parsed.difference(_clock().toUtc());
        if (!fromHeader.isNegative && fromHeader < fallback) return fromHeader;
      }
    }

    return fallback;
  }

  static DateTime? _parseHttpDate(String value) => parseHttpDate(value);

  Future<CachedEntry?> _readCache(String key) async {
    try {
      return await _cache.get(key);
    } catch (_) {
      // A broken cache degrades to no cache. It is never a reason to fail
      // a report.
      return null;
    }
  }

  Future<void> _writeCache(
    String key,
    Map<String, dynamic> payload,
    DateTime storedAt,
    Duration freshFor,
  ) async {
    try {
      await _cache.put(
        key,
        CachedEntry(
          key: key,
          payload: payload,
          storedAt: storedAt,
          freshFor: freshFor,
        ),
      );
    } catch (_) {
      // Ignored, as above.
    }
  }
}

/// Parses an RFC 1123 HTTP date, e.g. `Fri, 05 Dec 2026 01:02:03 GMT`.
///
/// Written out rather than pulled from `package:http_parser` so the
/// dependency list stays at the three the spec allows.
DateTime? parseHttpDate(String value) {
  const months = <String, int>{
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, //
    'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
  };
  final match = RegExp(
    r'^\w{3},\s+(\d{1,2})\s+(\w{3})\s+(\d{4})\s+'
    r'(\d{2}):(\d{2}):(\d{2})\s+GMT$',
    caseSensitive: false,
  ).firstMatch(value.trim());
  if (match == null) return null;

  final month = months[match.group(2)!.toLowerCase()];
  if (month == null) return null;

  return DateTime.utc(
    int.parse(match.group(3)!),
    month,
    int.parse(match.group(1)!),
    int.parse(match.group(4)!),
    int.parse(match.group(5)!),
    int.parse(match.group(6)!),
  );
}
