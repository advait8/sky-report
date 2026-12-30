/// The moon's behaviour over one local calendar day at one location.
library;

/// The eight named phases, in the order the moon passes through them.
enum MoonPhase {
  /// The moon is between the Earth and the sun, unlit from here.
  newMoon,

  /// Less than half lit and growing.
  waxingCrescent,

  /// Half lit and growing, a quarter of the way through the cycle.
  firstQuarter,

  /// More than half lit and growing.
  waxingGibbous,

  /// Opposite the sun, fully lit.
  fullMoon,

  /// More than half lit and shrinking.
  waningGibbous,

  /// Half lit and shrinking, three quarters of the way through the cycle.
  lastQuarter,

  /// Less than half lit and shrinking.
  waningCrescent;

  /// Whether this is one of the four phases that happen at an instant:
  /// new, first quarter, full and last quarter.
  bool get isPrincipal => index.isEven;
}

/// What the moon did on one local calendar day.
///
/// Unlike the sun, the moon skips a rise or a set about once a month at
/// every latitude, because it rises some 50 minutes later each day. So
/// [onlyRise] and [onlySet] are ordinary, and do not mean that a polar
/// period is starting.
enum MoonDayKind {
  /// The moon both rose and set, in either order.
  normal,

  /// The moon stayed below the horizon all day.
  neverRises,

  /// The moon stayed above the horizon all day.
  neverSets,

  /// The moon rose but did not set before the day ended.
  onlyRise,

  /// The moon set but did not rise before the day ended.
  onlySet;

  /// Whether the moon never crossed the horizon on this day.
  bool get isContinuous =>
      this == MoonDayKind.neverRises || this == MoonDayKind.neverSets;
}

/// Moon data for one local calendar day.
///
/// Every [DateTime] here is UTC. Use `SkyReport.toLocal` to display them
/// in the location's own zone.
class MoonDay {
  /// Creates a [MoonDay]. Prefer `Sky.moonFor`, which computes the fields.
  const MoonDay({
    required this.date,
    required this.kind,
    required this.instant,
    required this.phase,
    required this.phaseFraction,
    required this.illuminatedFraction,
    this.principalPhaseAt,
    this.moonrise,
    this.moonset,
    this.nextMoonrise,
    this.nextMoonset,
  });

  /// The local calendar date this describes, as a UTC-midnight value.
  ///
  /// A date label, not an instant: only year/month/day are meaningful.
  final DateTime date;

  /// Which kind of day this was.
  final MoonDayKind kind;

  /// The moment [phaseFraction] and [illuminatedFraction] describe, in UTC.
  ///
  /// The current time when [date] is today at the location, and local noon
  /// on any other date.
  final DateTime instant;

  /// The phase to show for this day.
  ///
  /// A new, quarter or full moon is an instant, not a day, so its name
  /// covers the local calendar day that contains it, as on a printed
  /// calendar. Every other day has the crescent or gibbous name between.
  final MoonPhase phase;

  /// Position in the lunar cycle at [instant], from 0 up to 1.
  ///
  /// 0 is new, 0.25 first quarter, 0.5 full and 0.75 last quarter.
  final double phaseFraction;

  /// How much of the disc is lit at [instant], from 0 to 1.
  final double illuminatedFraction;

  /// When the new, quarter or full moon named by [phase] happens, in UTC.
  /// Null on a day that contains none.
  final DateTime? principalPhaseAt;

  /// First moonrise in this local calendar day, or null if there is none.
  ///
  /// May be later than [moonset]: both are the events inside this calendar
  /// day, not the two ends of one pass across the sky.
  final DateTime? moonrise;

  /// First moonset in this local calendar day, or null if there is none.
  ///
  /// When the moon rises in the evening, this is the early-morning set of
  /// the pass that began the day before.
  final DateTime? moonset;

  /// First moonrise after this day, set only when [moonrise] is null.
  /// Null if none was found within the search horizon.
  final DateTime? nextMoonrise;

  /// First moonset after this day, set only when [moonset] is null.
  /// Null if none was found within the search horizon.
  final DateTime? nextMoonset;

  /// Whether the lit part is growing at [instant].
  bool get isWaxing => phaseFraction < 0.5;

  /// Whether the lit part is shrinking at [instant].
  bool get isWaning => !isWaxing;

  /// JSON representation, for caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'date': date.toIso8601String(),
        'kind': kind.name,
        'instant': instant.toIso8601String(),
        'phase': phase.name,
        'phaseFraction': phaseFraction,
        'illuminatedFraction': illuminatedFraction,
        'principalPhaseAt': principalPhaseAt?.toIso8601String(),
        'moonrise': moonrise?.toIso8601String(),
        'moonset': moonset?.toIso8601String(),
        'nextMoonrise': nextMoonrise?.toIso8601String(),
        'nextMoonset': nextMoonset?.toIso8601String(),
      };

  /// Rebuilds a [MoonDay] from [json].
  factory MoonDay.fromJson(Map<String, dynamic> json) {
    DateTime? parse(String key) {
      final raw = json[key] as String?;
      return raw == null ? null : DateTime.parse(raw).toUtc();
    }

    return MoonDay(
      date: DateTime.parse(json['date'] as String).toUtc(),
      kind: MoonDayKind.values.byName(json['kind'] as String),
      instant: DateTime.parse(json['instant'] as String).toUtc(),
      phase: MoonPhase.values.byName(json['phase'] as String),
      phaseFraction: (json['phaseFraction'] as num).toDouble(),
      illuminatedFraction: (json['illuminatedFraction'] as num).toDouble(),
      principalPhaseAt: parse('principalPhaseAt'),
      moonrise: parse('moonrise'),
      moonset: parse('moonset'),
      nextMoonrise: parse('nextMoonrise'),
      nextMoonset: parse('nextMoonset'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MoonDay &&
      other.date == date &&
      other.kind == kind &&
      other.instant == instant &&
      other.phase == phase &&
      other.phaseFraction == phaseFraction &&
      other.illuminatedFraction == illuminatedFraction &&
      other.principalPhaseAt == principalPhaseAt &&
      other.moonrise == moonrise &&
      other.moonset == moonset &&
      other.nextMoonrise == nextMoonrise &&
      other.nextMoonset == nextMoonset;

  @override
  int get hashCode => Object.hash(
      date,
      kind,
      instant,
      phase,
      phaseFraction,
      illuminatedFraction,
      principalPhaseAt,
      moonrise,
      moonset,
      nextMoonrise,
      nextMoonset);

  @override
  String toString() => 'MoonDay(${date.toIso8601String().split('T').first} '
      '${kind.name} ${phase.name} '
      '${(illuminatedFraction * 100).round()}% lit)';
}
