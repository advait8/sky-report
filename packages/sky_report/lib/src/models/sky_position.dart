/// Where something is in the sky.
library;

/// A direction in the sky for one place and one instant.
///
/// Both angles are for the centre of the disc, before refraction. Close to
/// the horizon the atmosphere lifts what people see by about half a
/// degree, so at the moment of moonrise or sunrise [altitude] is about
/// −0.8° rather than zero.
class SkyPosition {
  /// Creates a [SkyPosition].
  const SkyPosition({required this.altitude, required this.azimuth});

  /// Degrees above the horizon: 90 is overhead, negative is below.
  final double altitude;

  /// Degrees clockwise from true north, `[0, 360)`: 90 is east.
  final double azimuth;

  @override
  bool operator ==(Object other) =>
      other is SkyPosition &&
      other.altitude == altitude &&
      other.azimuth == azimuth;

  @override
  int get hashCode => Object.hash(altitude, azimuth);

  @override
  String toString() => 'SkyPosition(altitude: ${altitude.toStringAsFixed(2)}, '
      'azimuth: ${azimuth.toStringAsFixed(2)})';
}
