/// The sun's behaviour over one local calendar day at one location.
library;

/// What kind of sun day a location had.
///
/// Mapped from `daylight`'s `DayType` **by enum value**, never from its
/// `isNoChange`/`hasSunrise`/`hasSunset` flags: `allDay` and `allNight`
/// carry identical flags, so the flags cannot tell the midnight sun from
/// the polar night.
enum SunDayKind {
  /// The sun rose and set. The ordinary case.
  normal,

  /// The sun stayed below the horizon all day.
  polarNight,

  /// The sun stayed above the horizon all day.
  midnightSun,

  /// The sun rose but did not set — entering the midnight sun.
  riseOnly,

  /// The sun set but did not rise — entering the polar night.
  setOnly;

  /// Whether the sun never crossed the horizon on this day.
  bool get isContinuous =>
      this == SunDayKind.polarNight || this == SunDayKind.midnightSun;
}

/// Sun data for one local calendar day.
///
/// Every [DateTime] here is UTC. Use `SkyReport.toLocal` to display them
/// in the location's own zone.
class SunDay {
  /// Creates a [SunDay]. Prefer `Sky.sunFor`, which computes the fields.
  const SunDay({
    required this.date,
    required this.kind,
    required this.dayLength,
    required this.dayLengthChange,
    this.sunrise,
    this.sunset,
    this.civilDawn,
    this.civilDusk,
    this.solarNoon,
    this.nextSunrise,
    this.nextSunset,
  });

  /// The local calendar date this describes, as a UTC-midnight value.
  ///
  /// A date label, not an instant: only year/month/day are meaningful.
  final DateTime date;

  /// Which kind of day this was.
  final SunDayKind kind;

  /// Sunrise at the official zenith (90.833°), or null if the sun did not
  /// rise on this local day.
  final DateTime? sunrise;

  /// Sunset at the official zenith (90.833°), or null if the sun did not
  /// set on this local day.
  final DateTime? sunset;

  /// Start of civil twilight (96° zenith), or null.
  final DateTime? civilDawn;

  /// End of civil twilight (96° zenith), or null.
  final DateTime? civilDusk;

  /// Solar noon — the sun's meridian crossing. Defined at every latitude
  /// and on every day, including inside the polar night.
  final DateTime? solarNoon;

  /// Time between sunrise and sunset.
  ///
  /// 24 h for [SunDayKind.midnightSun] and zero for
  /// [SunDayKind.polarNight]. On a transition day it is measured from the
  /// single event to the local day boundary.
  final Duration dayLength;

  /// Signed change in [dayLength] against the previous local day.
  ///
  /// Positive means the days are getting longer.
  final Duration dayLengthChange;

  /// First sunrise after this day, set only when [kind] is
  /// [SunDayKind.polarNight]. Null if none was found within the search
  /// horizon.
  final DateTime? nextSunrise;

  /// First sunset after this day, set only when [kind] is
  /// [SunDayKind.midnightSun]. Null if none was found within the search
  /// horizon.
  final DateTime? nextSunset;

  /// Whether the sun was above the horizon for the whole day.
  bool get isMidnightSun => kind == SunDayKind.midnightSun;

  /// Whether the sun stayed below the horizon for the whole day.
  bool get isPolarNight => kind == SunDayKind.polarNight;

  /// JSON representation, for caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'date': date.toIso8601String(),
        'kind': kind.name,
        'dayLengthMs': dayLength.inMilliseconds,
        'dayLengthChangeMs': dayLengthChange.inMilliseconds,
        'sunrise': sunrise?.toIso8601String(),
        'sunset': sunset?.toIso8601String(),
        'civilDawn': civilDawn?.toIso8601String(),
        'civilDusk': civilDusk?.toIso8601String(),
        'solarNoon': solarNoon?.toIso8601String(),
        'nextSunrise': nextSunrise?.toIso8601String(),
        'nextSunset': nextSunset?.toIso8601String(),
      };

  /// Rebuilds a [SunDay] from [json].
  factory SunDay.fromJson(Map<String, dynamic> json) {
    DateTime? parse(String key) {
      final raw = json[key] as String?;
      return raw == null ? null : DateTime.parse(raw).toUtc();
    }

    return SunDay(
      date: DateTime.parse(json['date'] as String).toUtc(),
      kind: SunDayKind.values.firstWhere(
        (SunDayKind k) => k.name == json['kind'],
        orElse: () => SunDayKind.normal,
      ),
      dayLength: Duration(milliseconds: json['dayLengthMs'] as int),
      dayLengthChange: Duration(milliseconds: json['dayLengthChangeMs'] as int),
      sunrise: parse('sunrise'),
      sunset: parse('sunset'),
      civilDawn: parse('civilDawn'),
      civilDusk: parse('civilDusk'),
      solarNoon: parse('solarNoon'),
      nextSunrise: parse('nextSunrise'),
      nextSunset: parse('nextSunset'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SunDay &&
      other.date == date &&
      other.kind == kind &&
      other.sunrise == sunrise &&
      other.sunset == sunset &&
      other.civilDawn == civilDawn &&
      other.civilDusk == civilDusk &&
      other.solarNoon == solarNoon &&
      other.dayLength == dayLength &&
      other.dayLengthChange == dayLengthChange &&
      other.nextSunrise == nextSunrise &&
      other.nextSunset == nextSunset;

  @override
  int get hashCode => Object.hash(
      date,
      kind,
      sunrise,
      sunset,
      civilDawn,
      civilDusk,
      solarNoon,
      dayLength,
      dayLengthChange,
      nextSunrise,
      nextSunset);

  @override
  String toString() => 'SunDay(${date.toIso8601String().split('T').first} '
      '${kind.name} dayLength=$dayLength)';
}
