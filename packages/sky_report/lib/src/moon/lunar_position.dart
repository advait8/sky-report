/// Lunar position and phase for any instant.
library;

import 'dart:math' as math;

import '../astro/ephemeris.dart';
import '../astro/horizon.dart';
import '../models/sky_position.dart';

/// The moon's radius, from its ratio to the Earth's equatorial radius.
const double _moonRadiusKm = 0.2725076 * 6378.137;

/// Refraction at the horizon that almanacs assume: 34 arcminutes.
const double _horizonRefraction = 34 / 60;

/// Computes where the moon is, for one place and one instant.
///
/// The counterpart of `SolarPosition`. Pure, synchronous and offline.
class LunarPosition {
  /// Creates a [LunarPosition] calculator for a fixed location.
  const LunarPosition({required this.latitude, required this.longitude});

  /// Latitude in degrees, north positive.
  final double latitude;

  /// Longitude in degrees, east positive.
  final double longitude;

  /// The moon's altitude and azimuth at [utc], corrected for parallax.
  SkyPosition positionAt(DateTime utc) {
    final seen = _seenAt(utc);
    return SkyPosition(altitude: seen.altitude, azimuth: seen.azimuth);
  }

  /// The moon's altitude above the horizon, in degrees, at [utc].
  double altitudeAt(DateTime utc) => _seenAt(utc).altitude;

  /// The moon's azimuth at [utc], in degrees clockwise from true north.
  double azimuthAt(DateTime utc) => _seenAt(utc).azimuth;

  /// Position in the lunar cycle at [utc], from 0 (new) up to 1.
  ///
  /// This is how far the moon is ahead of the sun along the ecliptic, as a
  /// share of a full turn. It is the same everywhere on Earth.
  static double phaseFractionAt(DateTime utc) {
    final time = AstroTime(utc);
    return normalizeDegrees(moonAt(time).longitude - sunAt(time).longitude) /
        360;
  }

  /// How much of the moon's disc is lit at [utc], from 0 to 1.
  static double illuminatedFractionAt(DateTime utc) {
    final time = AstroTime(utc);
    final moon = moonAt(time);
    final sun = sunAt(time);
    final cosElongation = math.cos(radians(moon.latitude)) *
        math.cos(radians(moon.longitude - sun.longitude));
    final sinElongation =
        math.sqrt(math.max(0, 1 - cosElongation * cosElongation));
    final phaseAngle = math.atan2(
      sun.distanceKm * sinElongation,
      moon.distanceKm - sun.distanceKm * cosElongation,
    );
    return (1 + math.cos(phaseAngle)) / 2;
  }

  Topocentric _seenAt(DateTime utc) {
    final time = AstroTime(utc);
    return toTopocentric(
      moonAt(time),
      time,
      latitude: latitude,
      longitude: longitude,
    );
  }
}

/// How far the moon's upper limb is above the visible horizon, in degrees.
///
/// Zero at moonrise and moonset, by the almanac convention: a sea-level
/// horizon with 34′ of refraction, and the moon's apparent size at the time.
double moonLimbHeight(LunarPosition position, DateTime utc) {
  final seen = position._seenAt(utc);
  return seen.altitude +
      degrees(math.asin(_moonRadiusKm / seen.distanceKm)) +
      _horizonRefraction;
}

/// Every moonrise and moonset between [from] and [to].
///
/// Kept out of the public API; `MoonDay` is the supported way to read these.
List<HeightCrossing> moonCrossings(
  LunarPosition position, {
  required DateTime from,
  required DateTime to,
}) =>
    findCrossings(
      (DateTime utc) => moonLimbHeight(position, utc),
      from: from,
      to: to,
      step: const Duration(minutes: 20),
    );
