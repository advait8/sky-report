/// Turning a sky position into altitude and azimuth, and finding the
/// moments a body crosses the horizon.
library;

import 'dart:math' as math;

import 'ephemeris.dart';

const double _earthRadiusKm = 6378.137;

/// Polar over equatorial radius of the WGS 84 ellipsoid.
const double _earthAxisRatio = 0.99664719;

/// A direction and distance seen from a place on the Earth's surface.
typedef Topocentric = ({double altitude, double azimuth, double distanceKm});

/// Converts [position] to what an observer at sea level sees.
///
/// Subtracts the observer's own offset from the Earth's centre, which is
/// the parallax correction: up to 1° for the moon, nothing visible for the
/// sun. Refraction is not applied.
Topocentric toTopocentric(
  EclipticPosition position,
  AstroTime time, {
  required double latitude,
  required double longitude,
}) {
  final (ux, uy, uz) = position.equatorial(time);
  final phi = radians(latitude);
  final theta = radians(normalizeDegrees(time.siderealTime + longitude));

  // The observer, in Earth radii, from the reduced latitude.
  final u = math.atan(_earthAxisRatio * math.tan(phi));
  final distance = position.distanceKm / _earthRadiusKm;
  final x = ux * distance - math.cos(u) * math.cos(theta);
  final y = uy * distance - math.cos(u) * math.sin(theta);
  final z = uz * distance - _earthAxisRatio * math.sin(u);

  final outward = x * math.cos(theta) + y * math.sin(theta);
  final east = y * math.cos(theta) - x * math.sin(theta);
  final north = math.cos(phi) * z - math.sin(phi) * outward;
  final up = math.sin(phi) * z + math.cos(phi) * outward;
  final range = math.sqrt(x * x + y * y + z * z);

  return (
    altitude: degrees(math.asin((up / range).clamp(-1.0, 1.0))),
    azimuth: normalizeDegrees(degrees(math.atan2(east, north))),
    distanceKm: range * _earthRadiusKm,
  );
}

/// A sign change of a height curve.
typedef HeightCrossing = ({DateTime time, bool isRising});

/// Finds every zero of [height] within `[from, to]`, to the second.
///
/// [height] is in degrees and must turn no faster than the sky does. The
/// scan samples it every [step], and where a turning point could poke
/// through zero between two samples it finds that point too, so an arc of
/// a few minutes at the edge of a polar period is not skipped.
List<HeightCrossing> findCrossings(
  double Function(DateTime utc) height, {
  required DateTime from,
  required DateTime to,
  required Duration step,
}) {
  double heightAt(int ms) =>
      height(DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true));

  final stepMs = step.inMilliseconds;
  final endMs = to.millisecondsSinceEpoch;
  // The most a body can rise to a peak and still be inside one step.
  final stepDegrees = 15 * stepMs / Duration.millisecondsPerHour;
  final reach = stepDegrees * stepDegrees * math.pi / 360 + 0.01;

  final found = <HeightCrossing>[];
  void bracket(int lowMs, double low, int highMs, double high) {
    if ((low >= 0) == (high >= 0)) return;
    var a = lowMs;
    var b = highMs;
    while (b - a > 500) {
      final middle = (a + b) ~/ 2;
      if ((heightAt(middle) >= 0) == (low >= 0)) {
        a = middle;
      } else {
        b = middle;
      }
    }
    found.add((
      // Finer than a second is noise against real refraction.
      time: DateTime.fromMillisecondsSinceEpoch(
        ((a + b) / 2000).round() * 1000,
        isUtc: true,
      ),
      isRising: low < 0,
    ));
  }

  var time = from.millisecondsSinceEpoch;
  var value = heightAt(time);
  while (time < endMs) {
    final nextTime = math.min(time + stepMs, endMs);
    final next = heightAt(nextTime);

    if ((value >= 0) == (next >= 0) &&
        math.min(value.abs(), next.abs()) < reach) {
      final side = value >= 0 ? 1.0 : -1.0;
      final turn = _nearestToZero(heightAt, side, time, nextTime);
      final turnValue = heightAt(turn);
      bracket(time, value, turn, turnValue);
      bracket(turn, turnValue, nextTime, next);
    } else {
      bracket(time, value, nextTime, next);
    }
    time = nextTime;
    value = next;
  }
  return found;
}

/// Ternary search for where `side * height` is smallest.
int _nearestToZero(
  double Function(int ms) heightAt,
  double side,
  int from,
  int to,
) {
  var low = from;
  var high = to;
  while (high - low > 2000) {
    final third = (high - low) ~/ 3;
    if (side * heightAt(low + third) < side * heightAt(high - third)) {
      high -= third;
    } else {
      low += third;
    }
  }
  return (low + high) ~/ 2;
}
