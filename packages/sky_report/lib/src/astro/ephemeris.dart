/// Where the sun and moon are, seen from the centre of the Earth.
///
/// From Jean Meeus, *Astronomical Algorithms*, 2nd ed.: chapter 22
/// (nutation), 25 (sun), 47 (moon) and 48 (illumination). Good to about
/// 10 arcseconds for the moon and 40 for the sun, which is a second or two
/// of rise and set time at ordinary latitudes.
library;

import 'dart:math' as math;

import '../moon/lunar_series.dart';

/// Terrestrial Time minus Universal Time, in seconds.
///
/// Held at its mid-2020s value. It drifts by a second or so a year, and
/// the moon needs two seconds to move one arcsecond.
const double _deltaTSeconds = 69.2;

const double _kmPerAu = 149597870.7;

/// Degrees to radians.
double radians(double degrees) => degrees * math.pi / 180;

/// Radians to degrees.
double degrees(double radians) => radians * 180 / math.pi;

/// Normalises an angle in degrees into `[0, 360)`.
double normalizeDegrees(double value) => value % 360;

/// Normalises an angle in degrees into `[-180, 180)`.
double signedDegrees(double value) => (value + 180) % 360 - 180;

/// The time scales a position depends on, and the Earth's orientation.
class AstroTime {
  /// Evaluates the scales at [utc].
  factory AstroTime(DateTime utc) {
    final days =
        utc.millisecondsSinceEpoch / Duration.millisecondsPerDay - 10957.5;
    final t = (days + _deltaTSeconds / 86400) / 36525;

    // Nutation, chapter 22's short series (0.5″).
    final node = radians(normalizeDegrees(125.04452 - 1934.136261 * t));
    final sunLon = radians(normalizeDegrees(280.4665 + 36000.7698 * t));
    final moonLon = radians(normalizeDegrees(218.3165 + 481267.8813 * t));
    final nutation = (-17.20 * math.sin(node) -
            1.32 * math.sin(2 * sunLon) -
            0.23 * math.sin(2 * moonLon) +
            0.21 * math.sin(2 * node)) /
        3600;
    final nutationInObliquity = (9.20 * math.cos(node) +
            0.57 * math.cos(2 * sunLon) +
            0.10 * math.cos(2 * moonLon) -
            0.09 * math.cos(2 * node)) /
        3600;
    final obliquity = 23.4392911 - 0.0130042 * t + nutationInObliquity;
    final meanSidereal =
        280.46061837 + 360.98564736629 * days + 0.000387933 * t * t;

    return AstroTime._(
      t,
      nutation,
      obliquity,
      normalizeDegrees(meanSidereal + nutation * math.cos(radians(obliquity))),
    );
  }

  const AstroTime._(
    this.centuries,
    this.nutation,
    this.obliquity,
    this.siderealTime,
  );

  /// Julian centuries of Terrestrial Time since J2000.0.
  final double centuries;

  /// Nutation in longitude, degrees.
  final double nutation;

  /// True obliquity of the ecliptic, degrees.
  final double obliquity;

  /// Apparent sidereal time at Greenwich, degrees.
  final double siderealTime;

  /// The sun's mean anomaly, radians.
  double get _sunAnomaly => radians(normalizeDegrees(
        357.5291092 +
            35999.0502909 * centuries -
            0.0001536 * centuries * centuries,
      ));
}

/// An apparent position on the ecliptic, seen from the Earth's centre.
class EclipticPosition {
  /// Creates an [EclipticPosition].
  const EclipticPosition(this.longitude, this.latitude, this.distanceKm);

  /// Apparent longitude in degrees, `[0, 360)`.
  final double longitude;

  /// Latitude in degrees.
  final double latitude;

  /// Distance between centres, km.
  final double distanceKm;

  /// This direction as an equatorial unit vector.
  (double, double, double) equatorial(AstroTime time) {
    final l = radians(longitude);
    final b = radians(latitude);
    final e = radians(time.obliquity);
    return (
      math.cos(b) * math.cos(l),
      math.cos(b) * math.sin(l) * math.cos(e) - math.sin(b) * math.sin(e),
      math.cos(b) * math.sin(l) * math.sin(e) + math.sin(b) * math.cos(e),
    );
  }
}

/// The sun's apparent position. Meeus chapter 25, low accuracy.
EclipticPosition sunAt(AstroTime time) {
  final t = time.centuries;
  final m = time._sunAnomaly;
  final center = (1.914602 - 0.004817 * t - 0.000014 * t * t) * math.sin(m) +
      (0.019993 - 0.000101 * t) * math.sin(2 * m) +
      0.000289 * math.sin(3 * m);
  final eccentricity = 0.016708634 - 0.000042037 * t;
  final distanceAu = 1.000001018 *
      (1 - eccentricity * eccentricity) /
      (1 + eccentricity * math.cos(m + radians(center)));
  final aberration = -20.4898 / 3600 / distanceAu;
  return EclipticPosition(
    normalizeDegrees(280.46646 +
        36000.76983 * t +
        0.0003032 * t * t +
        center +
        time.nutation +
        aberration),
    0,
    distanceAu * _kmPerAu,
  );
}

/// The moon's apparent position. Meeus chapter 47, every tabulated term.
EclipticPosition moonAt(AstroTime time) {
  final t = time.centuries;
  final t2 = t * t;
  final t3 = t2 * t;
  final t4 = t3 * t;

  // Mean longitude, elongation, the moon's anomaly, argument of latitude.
  final meanLongitude = 218.3164477 +
      481267.88123421 * t -
      0.0015786 * t2 +
      t3 / 538841 -
      t4 / 65194000;
  final lp = radians(normalizeDegrees(meanLongitude));
  final d = radians(normalizeDegrees(297.8501921 +
      445267.1114034 * t -
      0.0018819 * t2 +
      t3 / 545868 -
      t4 / 113065000));
  final m = time._sunAnomaly;
  final mp = radians(normalizeDegrees(134.9633964 +
      477198.8675055 * t +
      0.0087414 * t2 +
      t3 / 69699 -
      t4 / 14712000));
  final f = radians(normalizeDegrees(93.2720950 +
      483202.0175233 * t -
      0.0036539 * t2 -
      t3 / 3526000 +
      t4 / 863310000));

  // Venus, Jupiter and the flattening of the Earth.
  final a1 = radians(normalizeDegrees(119.75 + 131.849 * t));
  final a2 = radians(normalizeDegrees(53.09 + 479264.290 * t));
  final a3 = radians(normalizeDegrees(313.45 + 481266.484 * t));
  var longitude =
      3958 * math.sin(a1) + 1962 * math.sin(lp - f) + 318 * math.sin(a2);
  var latitude = -2235 * math.sin(lp) +
      382 * math.sin(a3) +
      175 * math.sin(a1 - f) +
      175 * math.sin(a1 + f) +
      127 * math.sin(lp - mp) -
      115 * math.sin(lp + mp);
  var distance = 0.0;

  // Terms in the sun's anomaly shrink with the Earth's eccentricity.
  final e = 1 - 0.002516 * t - 0.0000074 * t2;
  double scale(int multipleOfM) => switch (multipleOfM.abs()) {
        0 => 1,
        1 => e,
        _ => e * e,
      };

  for (final term in kLongitudeDistanceTerms) {
    final angle = term[0] * d + term[1] * m + term[2] * mp + term[3] * f;
    final k = scale(term[1]);
    longitude += k * term[4] * math.sin(angle);
    distance += k * term[5] * math.cos(angle);
  }
  for (final term in kLatitudeTerms) {
    final angle = term[0] * d + term[1] * m + term[2] * mp + term[3] * f;
    latitude += scale(term[1]) * term[4] * math.sin(angle);
  }

  return EclipticPosition(
    normalizeDegrees(meanLongitude + longitude / 1e6 + time.nutation),
    latitude / 1e6,
    385000.56 + distance / 1000,
  );
}
