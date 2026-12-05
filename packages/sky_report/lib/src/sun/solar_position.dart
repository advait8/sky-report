/// Solar position, from NOAA's General Solar Position Calculations.
///
/// `package:daylight` computes sunrise and sunset but exposes no altitude,
/// and it derives the two events from independent approximations. Right at
/// the edge of the polar night that lets one resolve while the other
/// returns null, which reads as a sunset with no sunrise. Altitude is
/// single-valued and continuous, so it can settle those cases and locate a
/// crossing the event solver missed.
library;

import 'dart:math' as math;

/// Solar altitude in degrees at which sunrise and sunset are defined.
///
/// The sun's centre sits 0.8333° below the true horizon at the moment the
/// upper limb appears, accounting for refraction and the solar radius.
/// Equivalent to `daylight`'s `Zenith.official` (90.8333°).
const double kOfficialAltitude = -0.8333;

/// Solar altitude defining civil twilight, matching `Zenith.civil` (96°).
const double kCivilAltitude = -6.0;

/// Computes where the sun is, for one place and one instant.
class SolarPosition {
  /// Creates a [SolarPosition] calculator for a fixed location.
  const SolarPosition({required this.latitude, required this.longitude});

  /// Latitude in degrees, north positive.
  final double latitude;

  /// Longitude in degrees, east positive.
  final double longitude;

  /// The sun's altitude above the horizon, in degrees, at [utc].
  double altitudeAt(DateTime utc) {
    final time = utc.toUtc();
    final gamma = _fractionalYear(time);
    final declination = _declination(gamma);
    final equationOfTime = _equationOfTime(gamma);

    final minutesUtc = time.hour * 60 +
        time.minute +
        time.second / 60 +
        time.millisecond / 60000;
    // True solar time, in minutes, then the hour angle it implies.
    final trueSolarTime = minutesUtc + equationOfTime + 4 * longitude;
    final hourAngle = _degrees(trueSolarTime / 4 - 180);

    final latRad = _radians(latitude);
    final cosZenith = math.sin(latRad) * math.sin(declination) +
        math.cos(latRad) *
            math.cos(declination) *
            math.cos(_radians(hourAngle));
    final clamped = cosZenith.clamp(-1.0, 1.0);
    return 90.0 - _degreesOf(math.acos(clamped));
  }

  /// Solar noon, in UTC, for the UTC calendar date of [utcDate].
  DateTime solarNoonOn(DateTime utcDate) {
    final date = DateTime.utc(utcDate.year, utcDate.month, utcDate.day);
    final equationOfTime = _equationOfTime(_fractionalYear(date));
    final minutes = 720.0 - 4.0 * longitude - equationOfTime;
    return date.add(Duration(milliseconds: (minutes * 60000).round()));
  }

  /// Finds every horizon crossing at [altitude] within `[from, to)`.
  ///
  /// Scans on a coarse step for sign changes, then bisects each one to
  /// about a second. The step is small enough that it cannot skip over a
  /// full above-horizon excursion, even where the sun only grazes the
  /// horizon for a few minutes at the end of the polar night.
  List<SunCrossing> crossings({
    required DateTime from,
    required DateTime to,
    double altitude = kOfficialAltitude,
    Duration step = const Duration(minutes: 5),
  }) {
    final found = <SunCrossing>[];
    var previousTime = from.toUtc();
    var previous = altitudeAt(previousTime) - altitude;

    while (previousTime.isBefore(to)) {
      var nextTime = previousTime.add(step);
      if (nextTime.isAfter(to)) nextTime = to;
      final next = altitudeAt(nextTime) - altitude;

      if (previous != 0 && previous.sign != next.sign) {
        found.add(SunCrossing(
          time: _bisect(previousTime, nextTime, altitude),
          isRising: previous < next,
        ));
      }

      if (nextTime.isAtSameMomentAs(to)) break;
      previousTime = nextTime;
      previous = next;
    }
    return found;
  }

  /// Narrows a bracketed crossing to roughly one second.
  DateTime _bisect(DateTime low, DateTime high, double altitude) {
    var lowTime = low;
    var highTime = high;
    final lowSign = (altitudeAt(lowTime) - altitude).sign;

    while (highTime.difference(lowTime).inSeconds > 1) {
      final middle = lowTime.add(
        Duration(
          microseconds: highTime.difference(lowTime).inMicroseconds ~/ 2,
        ),
      );
      if ((altitudeAt(middle) - altitude).sign == lowSign) {
        lowTime = middle;
      } else {
        highTime = middle;
      }
    }
    // Round to the nearest second; sub-second precision is noise against
    // the roughly one-minute accuracy of the underlying series.
    final midpoint = lowTime.add(
      Duration(microseconds: highTime.difference(lowTime).inMicroseconds ~/ 2),
    );
    return DateTime.fromMillisecondsSinceEpoch(
      (midpoint.millisecondsSinceEpoch / 1000).round() * 1000,
      isUtc: true,
    );
  }

  double _fractionalYear(DateTime utc) {
    final startOfYear = DateTime.utc(utc.year);
    final daysInYear = _isLeapYear(utc.year) ? 366 : 365;
    final dayOfYear = DateTime.utc(utc.year, utc.month, utc.day)
            .difference(startOfYear)
            .inDays +
        1;
    final hour = utc.hour + utc.minute / 60;
    return 2 * math.pi / daysInYear * (dayOfYear - 1 + (hour - 12) / 24);
  }

  /// Solar declination in radians.
  double _declination(double gamma) =>
      0.006918 -
      0.399912 * math.cos(gamma) +
      0.070257 * math.sin(gamma) -
      0.006758 * math.cos(2 * gamma) +
      0.000907 * math.sin(2 * gamma) -
      0.002697 * math.cos(3 * gamma) +
      0.00148 * math.sin(3 * gamma);

  /// Equation of time, in minutes.
  double _equationOfTime(double gamma) =>
      229.18 *
      (0.000075 +
          0.001868 * math.cos(gamma) -
          0.032077 * math.sin(gamma) -
          0.014615 * math.cos(2 * gamma) -
          0.040849 * math.sin(2 * gamma));

  static bool _isLeapYear(int y) =>
      (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

  static double _radians(double degrees) => degrees * math.pi / 180;

  static double _degreesOf(double radians) => radians * 180 / math.pi;

  /// Normalises an angle into `[-180, 180)`.
  static double _degrees(double value) {
    var angle = value % 360;
    if (angle >= 180) angle -= 360;
    if (angle < -180) angle += 360;
    return angle;
  }
}

/// A moment at which the sun crossed a given altitude.
class SunCrossing {
  /// Creates a [SunCrossing].
  const SunCrossing({required this.time, required this.isRising});

  /// When the crossing happened, in UTC.
  final DateTime time;

  /// Whether the sun was on its way up. False means it was setting.
  final bool isRising;

  @override
  String toString() => '${isRising ? 'rise' : 'set'}@${time.toIso8601String()}';
}
