/// Turning NWS GeoJSON into this package's models.
///
/// Every function here tolerates missing and null fields. The only thing
/// that produces a `ParseError` is a payload whose top-level shape is not
/// what the endpoint is documented to return.
library;

import '../errors.dart';
import '../models/deep_equality.dart';
import '../models/geo.dart';
import '../models/weather.dart';
import '../models/zone.dart';
import '../units.dart';
import 'json_read.dart';

/// What `/points` tells us about a location.
class PointsData {
  /// Creates a [PointsData].
  const PointsData({
    this.forecastUrl,
    this.forecastHourlyUrl,
    this.observationStationsUrl,
    this.timeZone,
    this.gridId,
    this.city,
    this.state,
    this.forecastZone,
    this.countyZone,
  });

  /// URL of the seven-day forecast for this gridpoint.
  final String? forecastUrl;

  /// URL of the hourly forecast for this gridpoint.
  final String? forecastHourlyUrl;

  /// URL of the observation station list for this gridpoint.
  final String? observationStationsUrl;

  /// IANA zone NWS associates with the point. Not always correct — see
  /// `resolveTimeZone`, which corrects it at two known boundaries.
  final String? timeZone;

  /// Forecast office id, e.g. `AFG`.
  final String? gridId;

  /// Nearest city from `relativeLocation`.
  final String? city;

  /// Nearest city's state or territory.
  final String? state;

  /// The public forecast zone containing the point, e.g. `forecast/AKZ844`.
  /// Alerts list the zones they cover, so this is how a saved place is
  /// matched to an alert without a street address.
  final NwsZoneRef? forecastZone;

  /// The county (or borough) zone containing the point, e.g.
  /// `county/AKC090`.
  final NwsZoneRef? countyZone;

  /// Whether this point has a usable forecast grid.
  ///
  /// American Samoa returns HTTP 200 from `/points` with every grid field
  /// null, so a 200 is not on its own proof of coverage.
  bool get hasGrid => forecastUrl != null || forecastHourlyUrl != null;

  /// JSON representation, for caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'forecastUrl': forecastUrl,
        'forecastHourlyUrl': forecastHourlyUrl,
        'observationStationsUrl': observationStationsUrl,
        'timeZone': timeZone,
        'gridId': gridId,
        'city': city,
        'state': state,
        'forecastZone': forecastZone?.toJson(),
        'countyZone': countyZone?.toJson(),
      };

  /// Rebuilds a [PointsData] from [json].
  factory PointsData.fromJson(Map<String, dynamic> json) => PointsData(
        forecastUrl: json['forecastUrl'] as String?,
        forecastHourlyUrl: json['forecastHourlyUrl'] as String?,
        observationStationsUrl: json['observationStationsUrl'] as String?,
        timeZone: json['timeZone'] as String?,
        gridId: json['gridId'] as String?,
        city: json['city'] as String?,
        state: json['state'] as String?,
        forecastZone: _zoneRefFromJson(json['forecastZone']),
        countyZone: _zoneRefFromJson(json['countyZone']),
      );
}

NwsZoneRef? _zoneRefFromJson(Object? json) =>
    json is Map<String, dynamic> ? NwsZoneRef.fromJson(json) : null;

/// Parses a `/points` response.
PointsData parsePoints(Map<String, dynamic> body) {
  final properties = asMap(body['properties']);
  if (properties == null) {
    throw const ParseError('/points response has no properties object');
  }
  final relative = asMap(asMap(properties['relativeLocation'])?['properties']);
  return PointsData(
    forecastUrl: asString(properties['forecast']),
    forecastHourlyUrl: asString(properties['forecastHourly']),
    observationStationsUrl: asString(properties['observationStations']),
    timeZone: asString(properties['timeZone']),
    gridId: asString(properties['gridId']),
    city: asString(relative?['city']),
    state: asString(relative?['state']),
    forecastZone: NwsZoneRef.fromUrl(asString(properties['forecastZone'])),
    countyZone: NwsZoneRef.fromUrl(asString(properties['county'])),
  );
}

/// Parses a forecast or hourly-forecast response into periods.
///
/// Periods missing a start or end time are skipped: a period with no
/// extent cannot be placed on a timeline, and showing it at an invented
/// time would be worse than omitting it.
List<ForecastPeriod> parseForecastPeriods(Map<String, dynamic> body) {
  final properties = asMap(body['properties']);
  if (properties == null) {
    throw const ParseError('forecast response has no properties object');
  }
  final rawPeriods = asList(properties['periods']);
  if (rawPeriods == null) return const <ForecastPeriod>[];

  final periods = <ForecastPeriod>[];
  for (var i = 0; i < rawPeriods.length; i++) {
    final period = asMap(rawPeriods[i]);
    if (period == null) continue;
    final start = asUtcDateTime(period['startTime']);
    final end = asUtcDateTime(period['endTime']);
    if (start == null || end == null) continue;

    periods.add(ForecastPeriod(
      number: asInt(period['number']) ?? i + 1,
      name: asString(period['name']),
      startTime: start,
      endTime: end,
      isDaytime: asBool(period['isDaytime']) ?? true,
      temperature: asDouble(period['temperature']),
      temperatureUnit: asString(period['temperatureUnit']),
      temperatureTrend: asString(period['temperatureTrend']),
      probabilityOfPrecipitation:
          quantityValue(period['probabilityOfPrecipitation']),
      windSpeed: asString(period['windSpeed']),
      windDirection: asString(period['windDirection']),
      iconUrl: asString(period['icon']),
      shortForecast: asString(period['shortForecast']),
      detailedForecast: asString(period['detailedForecast']),
    ));
  }
  return periods;
}

/// Parses an observation-stations response into station identifiers, in
/// the order NWS returned them (nearest first).
List<String> parseStationIds(Map<String, dynamic> body) {
  final features = asList(body['features']);
  if (features == null) return const <String>[];
  final ids = <String>[];
  for (final feature in features) {
    final properties = asMap(asMap(feature)?['properties']);
    final id = asString(properties?['stationIdentifier']);
    if (id != null) ids.add(id);
  }
  return ids;
}

/// Parses a `/stations/{id}/observations/latest` response.
///
/// Returns null when the payload has no timestamp, since an observation
/// that cannot be placed in time cannot be judged for staleness.
CurrentConditions? parseObservation(Map<String, dynamic> body) {
  final properties = asMap(body['properties']);
  if (properties == null) return null;

  final observedAt = asUtcDateTime(properties['timestamp']);
  if (observedAt == null) return null;

  final stationId = asString(properties['stationId']) ??
      _stationIdFromUrl(asString(properties['station'])) ??
      'unknown';

  final temperatureC = quantityValue(properties['temperature']);
  final temperatureUnit = quantityUnit(properties['temperature']);

  // NWS gives wind chill or heat index, never both, and null when neither
  // applies — which is most of the year in most places.
  final windChillC = quantityValue(properties['windChill']);
  final heatIndexC = quantityValue(properties['heatIndex']);
  final feelsLikeC = windChillC ?? heatIndexC;
  final feelsLikeUnit = windChillC != null
      ? quantityUnit(properties['windChill'])
      : quantityUnit(properties['heatIndex']);

  final windSpeedKmh = quantityValue(properties['windSpeed']);
  final windDirection = quantityValue(properties['windDirection']);

  return CurrentConditions(
    stationId: stationId,
    stationName: asString(properties['stationName']),
    observedAt: observedAt,
    temperatureC: temperatureC,
    temperatureF: temperatureToFahrenheit(temperatureC, temperatureUnit),
    feelsLikeC: feelsLikeC,
    feelsLikeF: temperatureToFahrenheit(feelsLikeC, feelsLikeUnit),
    windSpeedKmh: windSpeedKmh,
    windSpeedMph:
        speedToMph(windSpeedKmh, quantityUnit(properties['windSpeed'])),
    windGustMph: speedToMph(quantityValue(properties['windGust']),
        quantityUnit(properties['windGust'])),
    windDirectionDegrees: windDirection,
    windDirectionCompass: degreesToCompass(windDirection),
    relativeHumidity: quantityValue(properties['relativeHumidity']),
    shortDescription: asString(properties['textDescription']),
    iconUrl: asString(properties['icon']),
  );
}

String? _stationIdFromUrl(String? url) {
  if (url == null) return null;
  final segments = Uri.tryParse(url)?.pathSegments;
  if (segments == null || segments.isEmpty) return null;
  return segments.last.isEmpty ? null : segments.last;
}

/// Parses an `/alerts/active` response.
///
/// Every event type is kept. Filtering to a subset — winter events, say —
/// would silently drop the flood warning that was the reason to look.
/// Results come back sorted by severity, then onset.
///
/// By default, messages explicitly marked `Test`, `Exercise`, `System` or
/// `Draft` are dropped, and so are `Cancel` messages, since neither
/// describes a hazard someone should act on. A missing or unrecognised
/// status is kept: on a safety feed, wrongly dropping a real warning is
/// the worse mistake. Set [includeNonActual] or [includeCancels] to keep
/// everything, for example to clear an alert the app already showed when
/// its cancellation arrives.
List<WeatherAlert> parseAlerts(
  Map<String, dynamic> body, {
  bool includeNonActual = false,
  bool includeCancels = false,
}) {
  final features = asList(body['features']);
  if (features == null) return const <WeatherAlert>[];

  final alerts = <WeatherAlert>[];
  for (final feature in features) {
    final featureMap = asMap(feature);
    final properties = asMap(featureMap?['properties']);
    if (properties == null) continue;

    final event = asString(properties['event']);
    final id = asString(properties['id']) ?? asString(featureMap?['id']);
    if (event == null || id == null) continue;

    final status = AlertStatus.parse(asString(properties['status']));
    final messageType =
        AlertMessageType.parse(asString(properties['messageType']));
    if (!includeNonActual &&
        status != AlertStatus.actual &&
        status != AlertStatus.unknown) {
      continue;
    }
    if (!includeCancels && messageType == AlertMessageType.cancel) continue;

    final geocode = asMap(properties['geocode']);

    alerts.add(WeatherAlert(
      id: id,
      event: event,
      severity: AlertSeverity.parse(asString(properties['severity'])),
      urgency: AlertUrgency.parse(asString(properties['urgency'])),
      certainty: AlertCertainty.parse(asString(properties['certainty'])),
      headline: asVerbatimString(properties['headline']),
      description: asVerbatimString(properties['description']),
      instruction: asVerbatimString(properties['instruction']),
      areaDescription: asString(properties['areaDesc']),
      senderName: asString(properties['senderName']),
      onset: asUtcDateTime(properties['onset']) ??
          asUtcDateTime(properties['effective']),
      ends: asUtcDateTime(properties['ends']),
      expires: asUtcDateTime(properties['expires']),
      sent: asUtcDateTime(properties['sent']) ??
          asUtcDateTime(properties['effective']),
      url: _httpUri(asString(properties['@id'])) ??
          _httpUri(asString(featureMap?['id'])),
      web: _httpUri(asString(properties['web'])),
      messageType: messageType,
      status: status,
      category: AlertCategory.parse(asString(properties['category'])),
      response: AlertResponse.parse(asString(properties['response'])),
      sender: asString(properties['sender']),
      references: _references(properties['references']),
      affectedZones: List<NwsZoneRef>.unmodifiable(
          asStringList(properties['affectedZones'])
              .map(NwsZoneRef.fromUrl)
              .whereType<NwsZoneRef>()),
      ugcCodes: asStringList(geocode?['UGC']),
      sameCodes: asStringList(geocode?['SAME']),
      eventCode: asStringListMap(properties['eventCode']),
      parameters: asStringListMap(properties['parameters']),
      geometry: GeoArea.fromGeoJson(featureMap?['geometry']),
      // A deep copy: the parsed body may be the cache's own object, and
      // nothing reached through raw should be able to change it.
      raw: deepUnmodifiable(properties) as Map<String, dynamic>,
    ));
  }

  alerts.sort(WeatherAlert.compare);
  return alerts;
}

List<AlertReference> _references(Object? value) {
  final references = <AlertReference>[];
  for (final item in asList(value) ?? const <dynamic>[]) {
    final reference = asMap(item);
    final identifier = asString(reference?['identifier']);
    if (reference == null || identifier == null) continue;
    references.add(AlertReference(
      identifier: identifier,
      sender: asString(reference['sender']),
      sent: asUtcDateTime(reference['sent']),
      url: _httpUri(asString(reference['@id'])),
    ));
  }
  return List<AlertReference>.unmodifiable(references);
}

/// Parses [value] as an absolute http(s) URL, or null.
Uri? _httpUri(String? value) {
  if (value == null) return null;
  final uri = Uri.tryParse(value);
  if (uri == null || !uri.hasAuthority) return null;
  return uri.isScheme('https') || uri.isScheme('http') ? uri : null;
}

/// Parses a `/zones/{type}/{zoneId}` response.
///
/// [type] is the type the zone was requested as; NWS's own `type` field
/// says `public` for forecast zones, which is not the path segment needed
/// to fetch it again.
NwsZone parseZone(Map<String, dynamic> body, {required String type}) {
  final properties = asMap(body['properties']);
  if (properties == null) {
    throw const ParseError('/zones response has no properties object');
  }
  final id = asString(properties['id']);
  if (id == null) {
    throw const ParseError('/zones response has no zone id');
  }
  return NwsZone(
    id: id,
    type: type,
    name: asString(properties['name']),
    state: asString(properties['state']),
    geometry: GeoArea.fromGeoJson(body['geometry']),
  );
}
