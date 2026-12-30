/// Solar position for any instant, from Meeus's low-accuracy solar theory.
///
/// `package:daylight` computes sunrise and sunset but exposes no altitude,
/// and it derives the two events from independent approximations. Right at
/// the edge of the polar night that lets one resolve while the other
/// returns null, which reads as a sunset with no sunrise. Altitude is
/// single-valued and continuous, so it can settle those cases and locate a
/// crossing the event solver missed.
library;

import 'dart:math' as math;

import '../astro/ephemeris.dart';
import '../astro/horizon.dart';
import '../models/sky_position.dart';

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

  /// The sun's altitude and azimuth at [utc].
  SkyPosition positionAt(DateTime utc) {
    final seen = _seenAt(utc);
    return SkyPosition(altitude: seen.altitude, azimuth: seen.azimuth);
  }

  /// The sun's altitude above the horizon, in degrees, at [utc].
  double altitudeAt(DateTime utc) => _seenAt(utc).altitude;

  /// The sun's azimuth at [utc], in degrees clockwise from true north.
  double azimuthAt(DateTime utc) => _seenAt(utc).azimuth;

  /// Solar noon, in UTC, for the UTC calendar date of [utcDate].
  DateTime solarNoonOn(DateTime utcDate) {
    // Start from mean noon, at most 17 minutes out, and correct by the hour
    // angle. The sun moves so little in that time that twice is plenty.
    var noon = DateTime.utc(utcDate.year, utcDate.month, utcDate.day).add(
      Duration(milliseconds: ((720 - 4 * longitude) * 60000).round()),
    );
    for (var i = 0; i < 2; i++) {
      final time = AstroTime(noon);
      final (x, y, _) = sunAt(time).equatorial(time);
      final rightAscension = degrees(math.atan2(y, x));
      final hourAngle =
          signedDegrees(time.siderealTime + longitude - rightAscension);
      noon = noon.subtract(
        Duration(milliseconds: (hourAngle * 4 * 60000).round()),
      );
    }
    return noon;
  }

  /// Finds every horizon crossing at [altitude] within `[from, to)`.
  ///
  /// Samples the altitude every [step] and narrows each sign change to the
  /// second. It also checks turning points between samples, so it does not
  /// skip the few minutes of sun at the edge of the polar night.
  List<SunCrossing> crossings({
    required DateTime from,
    required DateTime to,
    double altitude = kOfficialAltitude,
    Duration step = const Duration(minutes: 5),
  }) =>
      findCrossings(
        (DateTime utc) => altitudeAt(utc) - altitude,
        from: from,
        to: to,
        step: step,
      )
          .map((HeightCrossing c) =>
              SunCrossing(time: c.time, isRising: c.isRising))
          .toList();

  Topocentric _seenAt(DateTime utc) {
    final time = AstroTime(utc);
    return toTopocentric(
      sunAt(time),
      time,
      latitude: latitude,
      longitude: longitude,
    );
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
