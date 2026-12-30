/// Moon calculations for a location's own calendar day.
library;

import '../models/moon_day.dart';
import '../models/sky_location.dart';
import '../time/time_zones.dart';
import 'lunar_position.dart';

/// How far forward to look for the next moonrise or moonset.
///
/// The moon goes round the whole ecliptic in 27.3 days, so even close to
/// the poles it crosses the horizon within that time.
const int _searchHorizonDays = 30;

/// Computes [MoonDay] values. Pure, synchronous and offline.
class MoonCalculator {
  /// Creates a calculator for [location] interpreted in [zone].
  MoonCalculator({required SkyLocation location, required String zone})
      : _zone = zone,
        _position = LunarPosition(
          latitude: location.lat,
          longitude: location.lon,
        );

  final LunarPosition _position;
  final String _zone;

  /// Computes the [MoonDay] for the local calendar date [date].
  ///
  /// Phase and illumination are evaluated at [now] if it falls on that
  /// date, and at local noon otherwise.
  MoonDay forDate(DateTime date, {required DateTime now}) {
    final (start, end) = localDayUtc(date, _zone);

    // The day is half-open, so an event at the closing midnight is the
    // next day's.
    final events = moonCrossings(_position, from: start, to: end)
        .where((e) => !e.time.isBefore(start) && e.time.isBefore(end));
    final rise = events.where((e) => e.isRising).firstOrNull?.time;
    final set = events.where((e) => !e.isRising).firstOrNull?.time;

    final instant = !now.isBefore(start) && now.isBefore(end)
        ? now.toUtc()
        : localTimeUtc(date, _zone, hour: 12);
    final fraction = LunarPosition.phaseFractionAt(instant);
    final principal = _principalPhaseIn(start, end);

    return MoonDay(
      date: DateTime.utc(date.year, date.month, date.day),
      kind: _classify(rise: rise, set: set, start: start),
      instant: instant,
      phase:
          principal?.phase ?? MoonPhase.values[(fraction * 4).floor() * 2 + 1],
      phaseFraction: fraction,
      illuminatedFraction: LunarPosition.illuminatedFractionAt(instant),
      principalPhaseAt: principal?.time,
      moonrise: rise,
      moonset: set,
      nextMoonrise: rise == null ? _next(end, wantRising: true) : null,
      nextMoonset: set == null ? _next(end, wantRising: false) : null,
    );
  }

  MoonDayKind _classify({
    required DateTime? rise,
    required DateTime? set,
    required DateTime start,
  }) {
    if (rise != null && set != null) return MoonDayKind.normal;
    if (rise != null) return MoonDayKind.onlyRise;
    if (set != null) return MoonDayKind.onlySet;
    // Nothing crossed, so any moment of the day settles it.
    return moonLimbHeight(_position, start) >= 0
        ? MoonDayKind.neverSets
        : MoonDayKind.neverRises;
  }

  /// The new, quarter or full moon between [start] and [end], if any.
  ///
  /// They are about a week apart, so a day holds at most one.
  static ({MoonPhase phase, DateTime time})? _principalPhaseIn(
    DateTime start,
    DateTime end,
  ) {
    int quarterAt(int ms) => (LunarPosition.phaseFractionAt(
                DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true)) *
            4)
        .floor();

    var low = start.millisecondsSinceEpoch;
    var high = end.millisecondsSinceEpoch - 1;
    final quarter = quarterAt(high);
    if (quarterAt(low) == quarter) return null;
    while (high - low > 500) {
      final middle = (low + high) ~/ 2;
      if (quarterAt(middle) == quarter) {
        high = middle;
      } else {
        low = middle;
      }
    }
    return (
      phase: MoonPhase.values[quarter * 2],
      time: DateTime.fromMillisecondsSinceEpoch(
        high ~/ 1000 * 1000,
        isUtc: true,
      ),
    );
  }

  DateTime? _next(DateTime from, {required bool wantRising}) {
    for (var day = 0; day < _searchHorizonDays; day++) {
      final match = moonCrossings(
        _position,
        from: from.add(Duration(days: day)),
        to: from.add(Duration(days: day + 1)),
      ).where((e) => e.isRising == wantRising).firstOrNull;
      if (match != null) return match.time;
    }
    return null;
  }
}
