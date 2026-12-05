/// Turning NWS GeoJSON into this package's models.
///
/// Every function here tolerates missing and null fields. The only thing
/// that produces a `ParseError` is a payload whose top-level shape is not
/// what the endpoint is documented to return.
library;

import '../errors.dart';
import '../models/weather.dart';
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
      );
}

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
List<WeatherAlert> parseAlerts(Map<String, dynamic> body) {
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

    alerts.add(WeatherAlert(
      id: id,
      event: event,
      severity: AlertSeverity.parse(asString(properties['severity'])),
      urgency: AlertUrgency.parse(asString(properties['urgency'])),
      certainty: AlertCertainty.parse(asString(properties['certainty'])),
      headline: asString(properties['headline']),
      description: asString(properties['description']),
      instruction: asString(properties['instruction']),
      areaDescription: asString(properties['areaDesc']),
      senderName: asString(properties['senderName']),
      onset: asUtcDateTime(properties['onset']) ??
          asUtcDateTime(properties['effective']),
      ends: asUtcDateTime(properties['ends']),
      expires: asUtcDateTime(properties['expires']),
    ));
  }

  alerts.sort(WeatherAlert.compare);
  return alerts;
}
