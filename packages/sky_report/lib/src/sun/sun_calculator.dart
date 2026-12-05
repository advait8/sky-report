/// Sun calculations for a location's own calendar day.
///
/// ## Why this is a hybrid
///
/// `package:daylight` is the event solver this package is built around,
/// and it is accurate: against a published almanac at Fairbanks on the
/// December solstice it lands within about 30 seconds. But it has two
/// properties that make it unusable on its own here.
///
/// 1. **Events are pinned to the UTC calendar date of the input.**
///    `calculateEvent` returns `utcMidnight(input) + timeOfDayInUtc`, so
///    at Guam (UTC+10) the sunset lands a full day away from the local
///    day it belongs to.
/// 2. **Sunrise and sunset are solved independently.** At the edge of the
///    polar night one can resolve while the other returns null. At
///    Utqiaġvik on 2026-01-23 that yields `sunsetOnly` — a sunset with no
///    sunrise, which cannot happen.
///
/// So event *times* come from [SolarPosition], which derives a single
/// continuous altitude curve and bisects its horizon crossings. That is
/// self-consistent by construction, agrees with `daylight` to within
/// ~30 s wherever `daylight` is reliable, and is closer to the almanac at
/// high latitude. The continuous-day *classification* still maps from
/// `daylight`'s `DayType` enum value, as the spec requires — and never
/// from its `isNoChange`/`hasSunrise`/`hasSunset` flags, which are
/// identical for `allDay` and `allNight`.
library;

import 'package:daylight/daylight.dart';

import '../models/sky_location.dart';
import '../models/sun_day.dart';
import '../time/time_zones.dart';
import 'solar_position.dart';

/// How far forward to look for the sun's return or departure.
const int kContinuousDaySearchHorizonDays = 120;

/// How long after a sunrise to keep looking for the matching sunset
/// before concluding the sun is not going to set.
const Duration kArcPairingHorizon = Duration(hours: 48);

/// Computes [SunDay] values. Pure, synchronous and offline.
class SunCalculator {
  /// Creates a calculator for [location] interpreted in [zone].
  SunCalculator({required SkyLocation location, required String zone})
      : _zone = zone,
        _position = SolarPosition(
          latitude: location.lat,
          longitude: location.lon,
        ),
        _daylight = DaylightCalculator(
          DaylightLocation(location.lat, location.lon),
        );

  final SolarPosition _position;
  final DaylightCalculator _daylight;
  final String _zone;

  /// Computes the full [SunDay] for the local calendar date [date].
  ///
  /// Only [date]'s year, month and day are read; any time component is
  /// ignored, because a calendar date is not an instant.
  SunDay forDate(DateTime date) {
    final today = _solve(date);
    final yesterday = _solve(_shiftDays(date, -1));

    DateTime? nextSunrise;
    DateTime? nextSunset;
    if (today.kind == SunDayKind.polarNight) {
      nextSunrise = _searchForward(date, wantRising: true);
    } else if (today.kind == SunDayKind.midnightSun) {
      nextSunset = _searchForward(date, wantRising: false);
    }

    return SunDay(
      date: DateTime.utc(date.year, date.month, date.day),
      kind: today.kind,
      sunrise: today.sunrise,
      sunset: today.sunset,
      civilDawn: today.civilDawn,
      civilDusk: today.civilDusk,
      solarNoon: today.solarNoon,
      dayLength: today.dayLength,
      dayLengthChange: today.dayLength - yesterday.dayLength,
      nextSunrise: nextSunrise,
      nextSunset: nextSunset,
    );
  }

  // --- internals -----------------------------------------------------

  _Window _windowFor(DateTime date) {
    final start = startOfLocalDayUtc(
      year: date.year,
      month: date.month,
      day: date.day,
      zone: _zone,
    );
    final next = _shiftDays(date, 1);
    final end = startOfLocalDayUtc(
      year: next.year,
      month: next.month,
      day: next.day,
      zone: _zone,
    );
    return _Window(start, end);
  }

  _Solved _solve(DateTime date) {
    final window = _windowFor(date);

    final official = _position.crossings(from: window.start, to: window.end);
    final civil = _position.crossings(
      from: window.start,
      to: window.end,
      altitude: kCivilAltitude,
    );

    final arc = _pairArc(window, official, kOfficialAltitude);
    final civilArc = _pairArc(window, civil, kCivilAltitude);

    final kind = _classify(date: date, window: window, arc: arc);

    return _Solved(
      kind: kind,
      sunrise: arc.rise,
      sunset: arc.set,
      civilDawn: civilArc.rise,
      civilDusk: civilArc.set,
      solarNoon: _solarNoonIn(window),
      dayLength: _dayLength(kind: kind, window: window, arc: arc),
    );
  }

  /// Pairs the day's crossings into one above-horizon arc.
  ///
  /// The rule is *the rise in this local day, and the set that follows
  /// it* — not "the set that happens to fall in the same local day".
  /// At Fairbanks on the June solstice the sun sets at 00:47 and rises
  /// again at 02:56 on the same calendar day; that 00:47 set closes the
  /// previous day's arc. Pairing by calendar containment would report a
  /// negative day length on the longest day of the year. Almanacs use the
  /// same convention, listing that solstice sunset as 00:47 *next day*.
  _Arc _pairArc(_Window window, List<SunCrossing> inWindow, double altitude) {
    final rise = inWindow.where((SunCrossing c) => c.isRising).firstOrNull;

    if (rise == null) {
      // No rise today. Any set present closes an arc that began before
      // local midnight, so it is still this day's set.
      final set = inWindow.where((SunCrossing c) => !c.isRising).firstOrNull;
      return _Arc(rise: null, set: set?.time);
    }

    // Prefer a set later the same day; otherwise look into the following
    // days, which is where it lives through the high-latitude summer.
    final sameDay = inWindow
        .where((SunCrossing c) => !c.isRising && c.time.isAfter(rise.time))
        .firstOrNull;
    if (sameDay != null) {
      return _Arc(rise: rise.time, set: sameDay.time);
    }

    final later = _position
        .crossings(
          from: rise.time,
          to: rise.time.add(kArcPairingHorizon),
          altitude: altitude,
        )
        .where((SunCrossing c) => !c.isRising)
        .firstOrNull;
    return _Arc(rise: rise.time, set: later?.time);
  }

  SunDayKind _classify({
    required DateTime date,
    required _Window window,
    required _Arc arc,
  }) {
    if (arc.rise != null) {
      // A rise with no set inside two days means the midnight sun has
      // begun; the sun is up and staying up.
      return arc.set == null ? SunDayKind.riseOnly : SunDayKind.normal;
    }
    if (arc.set != null) return SunDayKind.setOnly;

    // The sun crossed nothing today: it was either up the whole time or
    // down the whole time. `daylight`'s DayType distinguishes these by
    // enum value; its boolean flags cannot, being identical for allDay
    // and allNight.
    final probe = DateTime.utc(date.year, date.month, date.day);
    switch (_daylight.calculateForDay(probe, Zenith.official).type) {
      case DayType.allDay:
        return SunDayKind.midnightSun;
      case DayType.allNight:
        return SunDayKind.polarNight;
      case DayType.sunriseAndSunset:
      case DayType.sunriseOnly:
      case DayType.sunsetOnly:
        // `daylight` placed events on this UTC date that our local-day
        // window excluded, so its verdict does not apply. Settle it from
        // the altitude curve, which is defined on every day everywhere.
        return _position.altitudeAt(_solarNoonIn(window) ?? window.start) >
                kOfficialAltitude
            ? SunDayKind.midnightSun
            : SunDayKind.polarNight;
    }
  }

  Duration _dayLength({
    required SunDayKind kind,
    required _Window window,
    required _Arc arc,
  }) {
    switch (kind) {
      case SunDayKind.normal:
        final length = arc.set!.difference(arc.rise!);
        return length.isNegative ? Duration.zero : length;
      case SunDayKind.midnightSun:
        // A flat 24 h by contract, even on the DST-transition days where
        // the local day is actually 23 or 25 hours long.
        return const Duration(hours: 24);
      case SunDayKind.polarNight:
        return Duration.zero;
      case SunDayKind.riseOnly:
        return window.end.difference(arc.rise!);
      case SunDayKind.setOnly:
        return arc.set!.difference(window.start);
    }
  }

  DateTime? _solarNoonIn(_Window window) {
    // Solar noon is within a day of UTC noon on one of three dates; which
    // one depends on the location's offset from UTC.
    for (var offset = -1; offset <= 1; offset++) {
      final noon = _position.solarNoonOn(
        window.start.add(Duration(days: offset)),
      );
      if (!noon.isBefore(window.start) && noon.isBefore(window.end)) {
        return noon;
      }
    }
    return null;
  }

  /// Walks forward a day at a time looking for the sun's return or
  /// departure. Only official crossings are computed, so this stays cheap
  /// across the full 120-day horizon.
  DateTime? _searchForward(DateTime from, {required bool wantRising}) {
    for (var i = 1; i <= kContinuousDaySearchHorizonDays; i++) {
      final window = _windowFor(_shiftDays(from, i));
      final match = _position
          .crossings(from: window.start, to: window.end)
          .where((SunCrossing c) => c.isRising == wantRising)
          .firstOrNull;
      if (match != null) return match.time;
    }
    return null;
  }

  /// Adds [days] calendar days to a date label, normalising overflow.
  static DateTime _shiftDays(DateTime date, int days) =>
      DateTime.utc(date.year, date.month, date.day + days);
}

/// The UTC half-open interval covering one local calendar day.
class _Window {
  const _Window(this.start, this.end);

  final DateTime start;
  final DateTime end;
}

/// One above-horizon arc: when the sun came up, and when it went down.
class _Arc {
  const _Arc({this.rise, this.set});

  final DateTime? rise;
  final DateTime? set;
}

/// One local day's results, before the cross-day fields are attached.
class _Solved {
  const _Solved({
    required this.kind,
    required this.dayLength,
    this.sunrise,
    this.sunset,
    this.civilDawn,
    this.civilDusk,
    this.solarNoon,
  });

  final SunDayKind kind;
  final Duration dayLength;
  final DateTime? sunrise;
  final DateTime? sunset;
  final DateTime? civilDawn;
  final DateTime? civilDusk;
  final DateTime? solarNoon;
}
