/// Weather models: observations, forecast periods, alerts and the result
/// wrapper that carries them.
library;

import '../errors.dart';
import 'deep_equality.dart';
import 'geo.dart';
import 'zone.dart';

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

/// CAP `msgType`: what this message does to the alert it describes.
enum AlertMessageType {
  /// A new alert.
  alert,

  /// Replaces one or more earlier messages, listed in
  /// `WeatherAlert.references`.
  update,

  /// Cancels one or more earlier messages, listed in
  /// `WeatherAlert.references`.
  cancel,

  /// Acknowledges receipt. Not normally seen from NWS.
  ack,

  /// Rejects a message. Not normally seen from NWS.
  error,

  /// Not stated, or a value we did not recognise.
  unknown;

  /// Parses a CAP message type, defaulting to [unknown].
  static AlertMessageType parse(String? raw) => _byName(values, raw, unknown);
}

/// CAP `status`: whether the message is real.
enum AlertStatus {
  /// Actionable by all targeted recipients. The only status a public app
  /// should normally show.
  actual,

  /// For exercise participants only.
  exercise,

  /// Network or system messages. Not about any hazard.
  system,

  /// Technical testing only. NWS sends a routine "Test Message" this way.
  test,

  /// A preliminary template. Not normally seen from NWS.
  draft,

  /// Not stated, or a value we did not recognise.
  unknown;

  /// Parses a CAP status, defaulting to [unknown].
  static AlertStatus parse(String? raw) => _byName(values, raw, unknown);
}

/// CAP `category`. NWS weather alerts are almost always [met].
enum AlertCategory {
  /// Geophysical, including landslides and tsunamis.
  geo,

  /// Meteorological, including floods.
  met,

  /// General emergency and public safety.
  safety,

  /// Law enforcement, military, homeland and local or private security.
  security,

  /// Rescue and recovery.
  rescue,

  /// Fire suppression and rescue.
  fire,

  /// Medical and public health.
  health,

  /// Pollution and other environmental.
  env,

  /// Public and private transportation.
  transport,

  /// Utility, telecommunication and other non-transport infrastructure.
  infra,

  /// Chemical, biological, radiological, nuclear or high-yield explosive.
  cbrne,

  /// Other events.
  other,

  /// Not stated, or a value we did not recognise.
  unknown;

  /// Parses a CAP category, defaulting to [unknown].
  static AlertCategory parse(String? raw) => _byName(values, raw, unknown);
}

/// CAP `responseType`: the action the issuer recommends.
enum AlertResponse {
  /// Take shelter in place.
  shelter,

  /// Relocate as instructed.
  evacuate,

  /// Make preparations.
  prepare,

  /// Execute a pre-planned activity.
  execute,

  /// Avoid the subject event.
  avoid,

  /// Attend to information sources.
  monitor,

  /// Evaluate the information in this message.
  assess,

  /// The event no longer poses a threat.
  allClear,

  /// No action recommended.
  none,

  /// Not stated, or a value we did not recognise.
  unknown;

  /// Parses a CAP response type, defaulting to [unknown].
  static AlertResponse parse(String? raw) => _byName(values, raw, unknown);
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

/// An earlier message that an update or cancel refers to.
class AlertReference {
  /// Creates an [AlertReference].
  const AlertReference({
    required this.identifier,
    this.sender,
    this.sent,
    this.url,
  });

  /// CAP identifier of the earlier message, the `urn:oid:` form. Compare
  /// with `WeatherAlert.id`.
  final String identifier;

  /// Sender of the earlier message, e.g. `w-nws.webmaster@noaa.gov`.
  final String? sender;

  /// When the earlier message was sent, in UTC.
  final DateTime? sent;

  /// The earlier message on api.weather.gov, when NWS gave one.
  final Uri? url;

  /// JSON representation.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'identifier': identifier,
        'sender': sender,
        'sent': sent?.toIso8601String(),
        'url': url?.toString(),
      };

  /// Rebuilds an [AlertReference] from [json].
  factory AlertReference.fromJson(Map<String, dynamic> json) {
    final sent = json['sent'] as String?;
    final url = json['url'] as String?;
    return AlertReference(
      identifier: json['identifier'] as String,
      sender: json['sender'] as String?,
      sent: sent == null ? null : DateTime.parse(sent).toUtc(),
      url: url == null ? null : Uri.tryParse(url),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AlertReference &&
      other.identifier == identifier &&
      other.sender == sender &&
      other.sent == sent &&
      other.url == url;

  @override
  int get hashCode => Object.hash(identifier, sender, sent, url);

  @override
  String toString() => 'AlertReference($identifier)';
}

/// An active NWS alert.
///
/// Every event type is kept, not only winter ones: a rip current
/// statement, a flood warning and a blizzard warning all arrive here.
///
/// [headline], [description] and [instruction] are exactly as NWS sent
/// them, including its hard line wraps. [raw] holds every property
/// untouched, for a "what the feed sends" view.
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
    this.sent,
    this.url,
    this.web,
    this.messageType = AlertMessageType.unknown,
    this.status = AlertStatus.unknown,
    this.category = AlertCategory.unknown,
    this.response = AlertResponse.unknown,
    this.sender,
    this.references = const <AlertReference>[],
    this.affectedZones = const <NwsZoneRef>[],
    this.ugcCodes = const <String>[],
    this.sameCodes = const <String>[],
    this.eventCode = const <String, List<String>>{},
    this.parameters = const <String, List<String>>{},
    this.geometry,
    this.raw,
  });

  /// CAP identifier, the `urn:oid:` form. Each update gets a new one; the
  /// earlier ids are listed in [references].
  final String id;

  /// Event name, e.g. `Winter Storm Warning`.
  final String event;

  /// How severe the event is.
  final AlertSeverity severity;

  /// How soon action is needed.
  final AlertUrgency urgency;

  /// How confident the office is that it will happen.
  final AlertCertainty certainty;

  /// One-line headline, usually including the valid period. Verbatim.
  final String? headline;

  /// Full prose description. Verbatim, including hard line wraps.
  final String? description;

  /// What the public should do. Often null. Verbatim.
  final String? instruction;

  /// Affected area in prose, e.g. `Coastal Broward County`.
  final String? areaDescription;

  /// Issuing office, e.g. `NWS Fairbanks AK`.
  final String? senderName;

  /// When the event begins, in UTC. Falls back to the `effective` time
  /// when NWS gives no onset. Null when neither is stated.
  final DateTime? onset;

  /// When the event ends, in UTC. Null when not stated.
  final DateTime? ends;

  /// When the alert message expires, in UTC.
  final DateTime? expires;

  /// When the message was issued, in UTC. CAP `sent`, falling back to
  /// `effective`.
  final DateTime? sent;

  /// This message on api.weather.gov: `@id`, or the feature `id`. Link to
  /// it as the original.
  final Uri? url;

  /// The `web` link NWS includes. Currently always
  /// `http://www.weather.gov`, not a page for this alert.
  final Uri? web;

  /// Whether this is a new alert, an update or a cancellation.
  final AlertMessageType messageType;

  /// Whether this is a real alert or a test, exercise or system message.
  final AlertStatus status;

  /// CAP category. `met` for weather.
  final AlertCategory category;

  /// The action NWS recommends, e.g. [AlertResponse.evacuate].
  final AlertResponse response;

  /// Sender address, e.g. `w-nws.webmaster@noaa.gov`.
  final String? sender;

  /// Earlier messages this one updates or cancels, oldest first as NWS
  /// lists them.
  final List<AlertReference> references;

  /// Zones the alert covers, from `affectedZones`.
  final List<NwsZoneRef> affectedZones;

  /// UGC zone codes, e.g. `AKZ795`, from `geocode.UGC`.
  final List<String> ugcCodes;

  /// SAME / FIPS codes, e.g. `002013`, from `geocode.SAME`.
  final List<String> sameCodes;

  /// Event codes by scheme, from `eventCode`, e.g.
  /// `{'SAME': ['BZW'], 'NationalWeatherService': ['BZW']}`.
  final Map<String, List<String>> eventCode;

  /// CAP parameters, from `parameters`: `NWSheadline`, `VTEC`,
  /// `BLOCKCHANNEL`, `WEAHandling`, `expiredReferences` and others.
  /// Values are lists, as NWS sends them.
  final Map<String, List<String>> parameters;

  /// The drawn warning polygon. Null when the alert is defined only by
  /// zones, which is most alerts; fetch [affectedZones] for an outline.
  final GeoArea? geometry;

  /// Every `properties` field exactly as NWS sent it. Read-only at every
  /// level.
  final Map<String, dynamic>? raw;

  /// Zone ids from [affectedZones], e.g. `['AKZ795']`.
  List<String> get affectedZoneIds =>
      affectedZones.map((NwsZoneRef z) => z.id).toList(growable: false);

  /// VTEC strings from [parameters]. Empty for non-VTEC products.
  List<String> get vtec => parameters['VTEC'] ?? const <String>[];

  /// `BLOCKCHANNEL` from [parameters]: channels this message must **not**
  /// be sent on, any of `EAS`, `NWEM` and `CMAS`. CMAS is Wireless
  /// Emergency Alerts, so a message that does not block it may have
  /// already reached phones directly.
  List<String> get blockChannels =>
      parameters['BLOCKCHANNEL'] ?? const <String>[];

  /// `WEAHandling` from [parameters], e.g. `['Imminent Threat']`. Present
  /// on messages flagged for Wireless Emergency Alerts.
  List<String> get weaHandling => parameters['WEAHandling'] ?? const <String>[];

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
        'sent': sent?.toIso8601String(),
        'url': url?.toString(),
        'web': web?.toString(),
        'messageType': messageType.name,
        'status': status.name,
        'category': category.name,
        'response': response.name,
        'sender': sender,
        'references': references.map((AlertReference r) => r.toJson()).toList(),
        'affectedZones':
            affectedZones.map((NwsZoneRef z) => z.toJson()).toList(),
        'ugcCodes': ugcCodes,
        'sameCodes': sameCodes,
        'eventCode': eventCode,
        'parameters': parameters,
        'geometry': geometry?.toGeoJson(),
        'raw': raw,
      };

  /// Rebuilds a [WeatherAlert] from [json].
  ///
  /// Reads 0.1.0 JSON too: every field added since then is optional and
  /// takes its constructor default when absent.
  factory WeatherAlert.fromJson(Map<String, dynamic> json) {
    DateTime? parse(String k) {
      final raw = json[k] as String?;
      return raw == null ? null : DateTime.parse(raw).toUtc();
    }

    Uri? uri(String k) {
      final raw = json[k] as String?;
      return raw == null ? null : Uri.tryParse(raw);
    }

    List<T> objects<T>(String k, T Function(Map<String, dynamic>) build) =>
        List<T>.unmodifiable(((json[k] as List<dynamic>?) ?? const <dynamic>[])
            .cast<Map<String, dynamic>>()
            .map(build));

    List<String> strings(String k) => List<String>.unmodifiable(
        ((json[k] as List<dynamic>?) ?? const <dynamic>[]).cast<String>());

    Map<String, List<String>> lists(String k) =>
        Map<String, List<String>>.unmodifiable(
          ((json[k] as Map<String, dynamic>?) ?? const <String, dynamic>{}).map(
              (String key, dynamic value) => MapEntry<String, List<String>>(
                  key,
                  List<String>.unmodifiable(
                      (value as List<dynamic>).cast<String>()))),
        );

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
      sent: parse('sent'),
      url: uri('url'),
      web: uri('web'),
      messageType: AlertMessageType.parse(json['messageType'] as String?),
      status: AlertStatus.parse(json['status'] as String?),
      category: AlertCategory.parse(json['category'] as String?),
      response: AlertResponse.parse(json['response'] as String?),
      sender: json['sender'] as String?,
      references: objects('references', AlertReference.fromJson),
      affectedZones: objects('affectedZones', NwsZoneRef.fromJson),
      ugcCodes: strings('ugcCodes'),
      sameCodes: strings('sameCodes'),
      eventCode: lists('eventCode'),
      parameters: lists('parameters'),
      geometry: GeoArea.fromGeoJson(json['geometry']),
      raw: deepUnmodifiable(json['raw']) as Map<String, dynamic>?,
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
      other.expires == expires &&
      other.sent == sent &&
      other.url == url &&
      other.web == web &&
      other.messageType == messageType &&
      other.status == status &&
      other.category == category &&
      other.response == response &&
      other.sender == sender &&
      deepEquals(other.references, references) &&
      deepEquals(other.affectedZones, affectedZones) &&
      deepEquals(other.ugcCodes, ugcCodes) &&
      deepEquals(other.sameCodes, sameCodes) &&
      deepEquals(other.eventCode, eventCode) &&
      deepEquals(other.parameters, parameters) &&
      other.geometry == geometry &&
      deepEquals(other.raw, raw);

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
        sent,
        url,
        web,
        messageType,
        status,
        category,
        response,
        sender,
        deepHash(references),
        deepHash(affectedZones),
        deepHash(ugcCodes),
        deepHash(sameCodes),
        deepHash(eventCode),
        deepHash(parameters),
        geometry,
        deepHash(raw),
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
  WeatherAlert? get mostSevereAlert => alerts.isEmpty ? null : alerts.first;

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
