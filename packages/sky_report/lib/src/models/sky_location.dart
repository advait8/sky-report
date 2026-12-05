/// A point on the globe, optionally named, optionally resolved to a zone.
library;

/// Number of decimal places coordinates are rounded to before leaving the
/// process. Two decimals is roughly 1.1 km of latitude — enough for a
/// gridpoint forecast, not enough to identify a household.
const int kCoordinatePrecision = 2;

/// An immutable location for which a report can be produced.
///
/// Coordinates are rounded to [kCoordinatePrecision] decimals on
/// construction, so a [SkyLocation] can never carry a precise fix. That
/// makes the privacy guarantee structural rather than a rule the call
/// sites have to remember.
class SkyLocation {
  /// Creates a location, rounding [lat] and [lon] to two decimals.
  ///
  /// Throws [ArgumentError] if the coordinates are not finite or fall
  /// outside the valid latitude/longitude ranges.
  SkyLocation({
    required double lat,
    required double lon,
    this.name,
    this.timeZone,
  })  : lat = _round(lat, 'lat', 90),
        lon = _round(lon, 'lon', 180);

  /// Latitude in degrees, north positive, rounded to two decimals.
  final double lat;

  /// Longitude in degrees, east positive, rounded to two decimals.
  final double lon;

  /// Optional display name, e.g. `'Fairbanks'`. Never sent to NWS.
  final String? name;

  /// IANA time zone id, once resolved. Null until a report resolves it.
  final String? timeZone;

  static double _round(double value, String field, double limit) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, field, 'must be finite');
    }
    if (value < -limit || value > limit) {
      throw ArgumentError.value(value, field, 'must be within ±$limit');
    }
    // Round half away from zero so −156.785 and 156.785 round symmetrically.
    const factor = 100.0; // 10 ^ kCoordinatePrecision
    final scaled = value * factor;
    final rounded = scaled.abs().round() * (scaled.isNegative ? -1 : 1);
    return rounded / factor;
  }

  /// The `lat,lon` string used in NWS paths and cache keys.
  ///
  /// Always two decimals, so `64.8` and `64.80` produce the same key.
  String get coordinateKey => '${lat.toStringAsFixed(kCoordinatePrecision)},'
      '${lon.toStringAsFixed(kCoordinatePrecision)}';

  /// Returns a copy with [timeZone] set.
  SkyLocation withTimeZone(String? zone) =>
      SkyLocation(lat: lat, lon: lon, name: name, timeZone: zone ?? timeZone);

  /// JSON representation, for caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'lat': lat,
        'lon': lon,
        if (name != null) 'name': name,
        if (timeZone != null) 'timeZone': timeZone,
      };

  /// Rebuilds a location from [json].
  factory SkyLocation.fromJson(Map<String, dynamic> json) => SkyLocation(
        lat: (json['lat'] as num).toDouble(),
        lon: (json['lon'] as num).toDouble(),
        name: json['name'] as String?,
        timeZone: json['timeZone'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      other is SkyLocation &&
      other.lat == lat &&
      other.lon == lon &&
      other.name == name &&
      other.timeZone == timeZone;

  @override
  int get hashCode => Object.hash(lat, lon, name, timeZone);

  @override
  String toString() =>
      'SkyLocation(${name ?? 'unnamed'} $coordinateKey'
      '${timeZone == null ? '' : ' $timeZone'})';
}
