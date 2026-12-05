/// Weather models: observations, forecast periods, alerts and the result
/// wrapper that carries them.
library;

import '../errors.dart';

/// How current the weather data is.
enum WeatherStatus {
  /// Fetched from the network during this call.
  fresh,

  /// Served from cache because the network failed. Up to 12 h old.
  stale,

  /// No usable data: the network failed and the cache was empty or too
  /// old, or the point is outside NWS coverage.
  unavailable,
}

/// CAP severity, ordered most to least severe.
///
/// Declaration order is the sort order, so [Enum.index] can be compared
/// directly.
enum AlertSeverity {
  /// Extraordinary threat to life or property.
  extreme,

  /// Significant threat to life or property.
  severe,

  /// Possible threat to life or property.
  moderate,

  /// Minimal to no known threat.
  minor,

  /// Severity unknown, or a value we did not recognise.
  unknown;

  /// Parses a CAP severity string, defaulting to [unknown].
  static AlertSeverity parse(String? raw) => _byName(values, raw, unknown);
}

/// CAP urgency, ordered most to least urgent.
enum AlertUrgency {
  /// Responsive action should be taken immediately.
  immediate,

  /// Responsive action should be taken soon.
  expected,

  /// Responsive action should be taken in the near future.
  future,

  /// Responsive action is no longer required.
  past,

  /// Urgency unknown, or a value we did not recognise.
  unknown;

  /// Parses a CAP urgency string, defaulting to [unknown].
  static AlertUrgency parse(String? raw) => _byName(values, raw, unknown);
}

/// CAP certainty, ordered most to least certain.
enum AlertCertainty {
  /// Determined to have occurred or to be ongoing.
  observed,

  /// Likely (probability > ~50%).
  likely,

  /// Possible but not likely.
  possible,

  /// Not expected to occur.
  unlikely,

  /// Certainty unknown, or a value we did not recognise.
  unknown;

  /// Parses a CAP certainty string, defaulting to [unknown].
  static AlertCertainty parse(String? raw) => _byName(values, raw, unknown);
}

T _byName<T extends Enum>(List<T> values, String? raw, T fallback) {
  if (raw == null) return fallback;
  final needle = raw.trim().toLowerCase();
  for (final value in values) {
    if (value.name.toLowerCase() == needle) return value;
  }
  return fallback;
}

/// The latest observation from a nearby station.
///
/// NWS serves SI units. Converted US-customary values sit alongside the
/// raw SI ones so a caller can display either without re-deriving.
class CurrentConditions {
  /// Creates a [CurrentConditions].
  const CurrentConditions({
    required this.stationId,
    required this.observedAt,
    this.stationName,
    this.temperatureF,
    this.temperatureC,
    this.feelsLikeF,
    this.feelsLikeC,
    this.windSpeedMph,
    this.windSpeedKmh,
    this.windGustMph,
    this.windDirectionDegrees,
    this.windDirectionCompass,
    this.relativeHumidity,
    this.shortDescription,
    this.iconUrl,
  });

  /// Station identifier, e.g. `PAFA`.
  final String stationId;

  /// Human-readable station name, e.g. `Fairbanks International Airport`.
  final String? stationName;

  /// When the observation was taken, in UTC.
  final DateTime observedAt;

  /// Air temperature in degrees Fahrenheit.
  final double? temperatureF;

  /// Air temperature as NWS served it, in degrees Celsius.
  final double? temperatureC;

  /// Apparent temperature in Fahrenheit: wind chill or heat index,
  /// whichever NWS supplied. Null when neither applies.
  final double? feelsLikeF;

  /// Apparent temperature in Celsius, as served.
  final double? feelsLikeC;

  /// Sustained wind speed in miles per hour.
  final double? windSpeedMph;

  /// Sustained wind speed as served, in km/h.
  final double? windSpeedKmh;

  /// Gust speed in miles per hour, when reported.
  final double? windGustMph;

  /// Wind direction in degrees, meteorological convention.
  final double? windDirectionDegrees;

  /// Wind direction as a 16-point compass label, e.g. `NNW`.
  final String? windDirectionCompass;

  /// Relative humidity as a percentage.
  final double? relativeHumidity;

  /// Short text description, e.g. `Mostly Cloudy`.
  final String? shortDescription;

  /// NWS icon URL for this observation.
  final String? iconUrl;

  /// Whether this observation has a usable temperature.
  ///
  /// Used to decide whether to fall back to the next station.
  bool get hasTemperature => temperatureC != null;

  /// How old the observation is relative to [now].
  Duration ageAt(DateTime now) => now.toUtc().difference(observedAt);

  /// JSON representation, for caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'stationId': stationId,
        'stationName': stationName,
        'observedAt': observedAt.toIso8601String(),
        'temperatureF': temperatureF,
        'temperatureC': temperatureC,
        'feelsLikeF': feelsLikeF,
        'feelsLikeC': feelsLikeC,
        'windSpeedMph': windSpeedMph,
        'windSpeedKmh': windSpeedKmh,
        'windGustMph': windGustMph,
        'windDirectionDegrees': windDirectionDegrees,
        'windDirectionCompass': windDirectionCompass,
        'relativeHumidity': relativeHumidity,
        'shortDescription': shortDescription,
        'iconUrl': iconUrl,
      };

  /// Rebuilds a [CurrentConditions] from [json].
  factory CurrentConditions.fromJson(Map<String, dynamic> json) {
    double? num_(String k) => (json[k] as num?)?.toDouble();
    return CurrentConditions(
      stationId: json['stationId'] as String,
      stationName: json['stationName'] as String?,
      observedAt: DateTime.parse(json['observedAt'] as String).toUtc(),
      temperatureF: num_('temperatureF'),
      temperatureC: num_('temperatureC'),
      feelsLikeF: num_('feelsLikeF'),
      feelsLikeC: num_('feelsLikeC'),
      windSpeedMph: num_('windSpeedMph'),
      windSpeedKmh: num_('windSpeedKmh'),
      windGustMph: num_('windGustMph'),
      windDirectionDegrees: num_('windDirectionDegrees'),
      windDirectionCompass: json['windDirectionCompass'] as String?,
      relativeHumidity: num_('relativeHumidity'),
      shortDescription: json['shortDescription'] as String?,
      iconUrl: json['iconUrl'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CurrentConditions &&
      other.stationId == stationId &&
      other.stationName == stationName &&
      other.observedAt == observedAt &&
      other.temperatureF == temperatureF &&
      other.temperatureC == temperatureC &&
      other.feelsLikeF == feelsLikeF &&
      other.feelsLikeC == feelsLikeC &&
      other.windSpeedMph == windSpeedMph &&
      other.windSpeedKmh == windSpeedKmh &&
      other.windGustMph == windGustMph &&
      other.windDirectionDegrees == windDirectionDegrees &&
      other.windDirectionCompass == windDirectionCompass &&
      other.relativeHumidity == relativeHumidity &&
      other.shortDescription == shortDescription &&
      other.iconUrl == iconUrl;

  @override
  int get hashCode => Object.hashAll(<Object?>[
        stationId,
        stationName,
        observedAt,
        temperatureF,
        temperatureC,
        feelsLikeF,
        feelsLikeC,
        windSpeedMph,
        windSpeedKmh,
        windGustMph,
        windDirectionDegrees,
        windDirectionCompass,
        relativeHumidity,
        shortDescription,
        iconUrl,
      ]);

  @override
  String toString() =>
      'CurrentConditions($stationId ${temperatureF?.toStringAsFixed(0)}°F '
      '${shortDescription ?? ''})';
}

/// One period of an NWS forecast — an hour for hourly, a day or night half
/// for the seven-day forecast.
class ForecastPeriod {
  /// Creates a [ForecastPeriod].
  const ForecastPeriod({
    required this.number,
    required this.startTime,
    required this.endTime,
    required this.isDaytime,
    this.name,
    this.temperature,
    this.temperatureUnit,
    this.temperatureTrend,
    this.probabilityOfPrecipitation,
    this.windSpeed,
    this.windDirection,
    this.iconUrl,
    this.shortForecast,
    this.detailedForecast,
  });

  /// Sequence number within the forecast, starting at 1.
  final int number;

  /// Period label, e.g. `Tonight` or `Saturday`. Empty for hourly.
  final String? name;

  /// Period start, in UTC.
  final DateTime startTime;

  /// Period end, in UTC.
  final DateTime endTime;

  /// Whether this period is a daytime period.
  final bool isDaytime;

  /// Temperature in [temperatureUnit]. NWS forecasts are already in °F.
  final double? temperature;

  /// Unit for [temperature], normally `F`.
  final String? temperatureUnit;

  /// `rising`, `falling`, or null.
  final String? temperatureTrend;

  /// Chance of precipitation as a percentage, when given.
  final double? probabilityOfPrecipitation;

  /// Wind speed as NWS phrases it, e.g. `5 to 10 mph`.
  final String? windSpeed;

  /// Wind direction as a compass label, e.g. `NNW`.
  final String? windDirection;

  /// NWS icon URL for the period.
  final String? iconUrl;

  /// One-line summary, e.g. `Partly Sunny`.
  final String? shortForecast;

  /// Prose summary. Empty for hourly periods.
  final String? detailedForecast;

  /// How long this period covers.
  Duration get duration => endTime.difference(startTime);

  /// JSON representation, for caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'number': number,
        'name': name,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'isDaytime': isDaytime,
        'temperature': temperature,
        'temperatureUnit': temperatureUnit,
        'temperatureTrend': temperatureTrend,
        'probabilityOfPrecipitation': probabilityOfPrecipitation,
        'windSpeed': windSpeed,
        'windDirection': windDirection,
        'iconUrl': iconUrl,
        'shortForecast': shortForecast,
        'detailedForecast': detailedForecast,
      };

  /// Rebuilds a [ForecastPeriod] from [json].
  factory ForecastPeriod.fromJson(Map<String, dynamic> json) => ForecastPeriod(
        number: json['number'] as int,
        name: json['name'] as String?,
        startTime: DateTime.parse(json['startTime'] as String).toUtc(),
        endTime: DateTime.parse(json['endTime'] as String).toUtc(),
        isDaytime: json['isDaytime'] as bool? ?? true,
        temperature: (json['temperature'] as num?)?.toDouble(),
        temperatureUnit: json['temperatureUnit'] as String?,
        temperatureTrend: json['temperatureTrend'] as String?,
        probabilityOfPrecipitation:
            (json['probabilityOfPrecipitation'] as num?)?.toDouble(),
        windSpeed: json['windSpeed'] as String?,
        windDirection: json['windDirection'] as String?,
        iconUrl: json['iconUrl'] as String?,
        shortForecast: json['shortForecast'] as String?,
        detailedForecast: json['detailedForecast'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      other is ForecastPeriod &&
      other.number == number &&
      other.name == name &&
      other.startTime == startTime &&
      other.endTime == endTime &&
      other.isDaytime == isDaytime &&
      other.temperature == temperature &&
      other.temperatureUnit == temperatureUnit &&
      other.temperatureTrend == temperatureTrend &&
      other.probabilityOfPrecipitation == probabilityOfPrecipitation &&
      other.windSpeed == windSpeed &&
      other.windDirection == windDirection &&
      other.iconUrl == iconUrl &&
      other.shortForecast == shortForecast &&
      other.detailedForecast == detailedForecast;

  @override
  int get hashCode => Object.hashAll(<Object?>[
        number,
        name,
        startTime,
        endTime,
        isDaytime,
        temperature,
        temperatureUnit,
        temperatureTrend,
        probabilityOfPrecipitation,
        windSpeed,
        windDirection,
        iconUrl,
        shortForecast,
        detailedForecast,
      ]);

  @override
  String toString() => 'ForecastPeriod($number ${name ?? ''} '
      '${temperature?.toStringAsFixed(0)}°${temperatureUnit ?? ''})';
}

/// An active NWS alert.
///
/// Every event type is kept, not only winter ones: a rip current
/// statement, a flood warning and a blizzard warning all arrive here.
class WeatherAlert {
  /// Creates a [WeatherAlert].
  const WeatherAlert({
    required this.id,
    required this.event,
    required this.severity,
    required this.urgency,
    required this.certainty,
    this.headline,
    this.description,
    this.instruction,
    this.areaDescription,
    this.senderName,
    this.onset,
    this.ends,
    this.expires,
  });

  /// CAP identifier, stable across updates to the same alert.
  final String id;

  /// Event name, e.g. `Winter Storm Warning`.
  final String event;

  /// How severe the event is.
  final AlertSeverity severity;

  /// How soon action is needed.
  final AlertUrgency urgency;

  /// How confident the office is that it will happen.
  final AlertCertainty certainty;

  /// One-line headline, usually including the valid period.
  final String? headline;

  /// Full prose description.
  final String? description;

  /// What the public should do. Often null.
  final String? instruction;

  /// Affected area in prose, e.g. `Coastal Broward County`.
  final String? areaDescription;

  /// Issuing office, e.g. `NWS Fairbanks AK`.
  final String? senderName;

  /// When the event begins, in UTC. Null when not stated.
  final DateTime? onset;

  /// When the event ends, in UTC. Null when not stated.
  final DateTime? ends;

  /// When the alert message expires, in UTC.
  final DateTime? expires;

  /// [ends] when present, otherwise [expires].
  DateTime? get effectiveEnd => ends ?? expires;

  /// Orders alerts by severity, then by onset.
  ///
  /// Alerts with no onset sort last within their severity rather than
  /// jumping to the front, which is what a null-first comparison would do.
  static int compare(WeatherAlert a, WeatherAlert b) {
    final bySeverity = a.severity.index.compareTo(b.severity.index);
    if (bySeverity != 0) return bySeverity;
    final aOnset = a.onset;
    final bOnset = b.onset;
    if (aOnset == null && bOnset == null) return a.event.compareTo(b.event);
    if (aOnset == null) return 1;
    if (bOnset == null) return -1;
    final byOnset = aOnset.compareTo(bOnset);
    return byOnset != 0 ? byOnset : a.event.compareTo(b.event);
  }

  /// JSON representation, for caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'event': event,
        'severity': severity.name,
        'urgency': urgency.name,
        'certainty': certainty.name,
        'headline': headline,
        'description': description,
        'instruction': instruction,
        'areaDescription': areaDescription,
        'senderName': senderName,
        'onset': onset?.toIso8601String(),
        'ends': ends?.toIso8601String(),
        'expires': expires?.toIso8601String(),
      };

  /// Rebuilds a [WeatherAlert] from [json].
  factory WeatherAlert.fromJson(Map<String, dynamic> json) {
    DateTime? parse(String k) {
      final raw = json[k] as String?;
      return raw == null ? null : DateTime.parse(raw).toUtc();
    }

    return WeatherAlert(
      id: json['id'] as String,
      event: json['event'] as String,
      severity: AlertSeverity.parse(json['severity'] as String?),
      urgency: AlertUrgency.parse(json['urgency'] as String?),
      certainty: AlertCertainty.parse(json['certainty'] as String?),
      headline: json['headline'] as String?,
      description: json['description'] as String?,
      instruction: json['instruction'] as String?,
      areaDescription: json['areaDescription'] as String?,
      senderName: json['senderName'] as String?,
      onset: parse('onset'),
      ends: parse('ends'),
      expires: parse('expires'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WeatherAlert &&
      other.id == id &&
      other.event == event &&
      other.severity == severity &&
      other.urgency == urgency &&
      other.certainty == certainty &&
      other.headline == headline &&
      other.description == description &&
      other.instruction == instruction &&
      other.areaDescription == areaDescription &&
      other.senderName == senderName &&
      other.onset == onset &&
      other.ends == ends &&
      other.expires == expires;

  @override
  int get hashCode => Object.hashAll(<Object?>[
        id,
        event,
        severity,
        urgency,
        certainty,
        headline,
        description,
        instruction,
        areaDescription,
        senderName,
        onset,
        ends,
        expires,
      ]);

  @override
  String toString() => 'WeatherAlert($event ${severity.name})';
}

/// The weather half of a report.
///
/// A [WeatherResult] is always returned, even when everything failed: the
/// sun half of the report does not depend on the network and must not be
/// held hostage to it.
class WeatherResult {
  /// Creates a [WeatherResult].
  const WeatherResult({
    required this.status,
    required this.fetchedAt,
    this.current,
    this.hourly = const <ForecastPeriod>[],
    this.daily = const <ForecastPeriod>[],
    this.alerts = const <WeatherAlert>[],
    this.error,
  });

  /// A result carrying nothing but a reason.
  const WeatherResult.unavailable({
    required this.fetchedAt,
    required SkyError this.error,
  })  : status = WeatherStatus.unavailable,
        current = null,
        hourly = const <ForecastPeriod>[],
        daily = const <ForecastPeriod>[],
        alerts = const <WeatherAlert>[];

  /// Whether this is live, cached-but-usable, or absent.
  final WeatherStatus status;

  /// When the underlying data was retrieved from NWS, in UTC.
  ///
  /// For [WeatherStatus.stale] this is the original fetch time, not the
  /// time the cache was read — that is the number a staleness badge needs.
  final DateTime fetchedAt;

  /// Latest station observation, when one could be obtained.
  final CurrentConditions? current;

  /// Next 24–48 hours, one period per hour.
  final List<ForecastPeriod> hourly;

  /// Seven-day forecast, as alternating day and night periods.
  final List<ForecastPeriod> daily;

  /// Active alerts, sorted by severity then onset.
  final List<WeatherAlert> alerts;

  /// Why data is missing or incomplete. Null when everything succeeded.
  final SkyError? error;

  /// Whether there is anything at all to show.
  bool get hasData =>
      current != null ||
      hourly.isNotEmpty ||
      daily.isNotEmpty ||
      alerts.isNotEmpty;

  /// The most severe active alert, or null.
  WeatherAlert? get mostSevereAlert =>
      alerts.isEmpty ? null : alerts.first;

  /// Returns a copy with the given fields replaced.
  WeatherResult copyWith({
    WeatherStatus? status,
    DateTime? fetchedAt,
    CurrentConditions? current,
    List<ForecastPeriod>? hourly,
    List<ForecastPeriod>? daily,
    List<WeatherAlert>? alerts,
    SkyError? error,
  }) =>
      WeatherResult(
        status: status ?? this.status,
        fetchedAt: fetchedAt ?? this.fetchedAt,
        current: current ?? this.current,
        hourly: hourly ?? this.hourly,
        daily: daily ?? this.daily,
        alerts: alerts ?? this.alerts,
        error: error ?? this.error,
      );

  /// JSON representation, for caching.
  ///
  /// [error] is deliberately not serialised: a cached payload is replayed
  /// as data, and the failure that happened to accompany it the first time
  /// is not true of the replay.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'status': status.name,
        'fetchedAt': fetchedAt.toIso8601String(),
        'current': current?.toJson(),
        'hourly': hourly.map((ForecastPeriod p) => p.toJson()).toList(),
        'daily': daily.map((ForecastPeriod p) => p.toJson()).toList(),
        'alerts': alerts.map((WeatherAlert a) => a.toJson()).toList(),
      };

  /// Rebuilds a [WeatherResult] from [json].
  factory WeatherResult.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) build) {
      final raw = json[key] as List<dynamic>?;
      if (raw == null) return <T>[];
      return raw
          .cast<Map<String, dynamic>>()
          .map(build)
          .toList(growable: false);
    }

    final currentJson = json['current'] as Map<String, dynamic>?;
    return WeatherResult(
      status: _byName(WeatherStatus.values, json['status'] as String?,
          WeatherStatus.unavailable),
      fetchedAt: DateTime.parse(json['fetchedAt'] as String).toUtc(),
      current:
          currentJson == null ? null : CurrentConditions.fromJson(currentJson),
      hourly: list('hourly', ForecastPeriod.fromJson),
      daily: list('daily', ForecastPeriod.fromJson),
      alerts: list('alerts', WeatherAlert.fromJson),
    );
  }

  @override
  String toString() => 'WeatherResult(${status.name}, '
      'current=${current != null}, hourly=${hourly.length}, '
      'daily=${daily.length}, alerts=${alerts.length})';
}
