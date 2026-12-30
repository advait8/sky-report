/// A minimal typed form of GeoJSON Polygon and MultiPolygon geometry.
///
/// Enough to draw an alert or zone outline on a map. No projection, no
/// geometry operations, and no geo dependency: callers that need those
/// can hand [GeoArea.polygons] to whatever map library they already use.
library;

import 'deep_equality.dart';

/// A position in decimal degrees.
///
/// GeoJSON writes positions as `[lon, lat]`. This type names the two
/// so nobody has to remember which way round they go.
class GeoPoint {
  /// Creates a [GeoPoint].
  const GeoPoint(this.lat, this.lon);

  /// Latitude in degrees, north positive.
  final double lat;

  /// Longitude in degrees, east positive.
  final double lon;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lon == lon;

  @override
  int get hashCode => Object.hash(lat, lon);

  @override
  String toString() => 'GeoPoint($lat, $lon)';
}

/// One polygon: an outer ring, then any holes.
///
/// Rings are closed as GeoJSON requires, so the first and last points are
/// the same. They are kept exactly as NWS sent them.
class GeoPolygon {
  /// Creates a [GeoPolygon].
  const GeoPolygon(this.rings);

  /// The outer ring first, then holes. Never empty for a parsed polygon.
  final List<List<GeoPoint>> rings;

  /// The outer boundary.
  List<GeoPoint> get outer => rings.isEmpty ? const <GeoPoint>[] : rings.first;

  /// Holes cut out of [outer]. Usually empty.
  List<List<GeoPoint>> get holes =>
      rings.length <= 1 ? const <List<GeoPoint>>[] : rings.sublist(1);

  @override
  bool operator ==(Object other) =>
      other is GeoPolygon && deepEquals(other.rings, rings);

  @override
  int get hashCode => deepHash(rings);

  @override
  String toString() => 'GeoPolygon(${rings.length} ring(s), '
      '${outer.length} outer point(s))';
}

/// Which GeoJSON geometry type a [GeoArea] came from.
enum GeoAreaType {
  /// A single `Polygon`.
  polygon,

  /// A `MultiPolygon`. Coastal and island zones are usually one of these.
  multiPolygon,
}

/// An area made of one or more polygons, from GeoJSON `Polygon` or
/// `MultiPolygon`.
class GeoArea {
  /// Creates a [GeoArea].
  const GeoArea({required this.type, required this.polygons});

  /// The GeoJSON type this came from, so it can be written back the same
  /// way.
  final GeoAreaType type;

  /// The polygons. One for [GeoAreaType.polygon].
  final List<GeoPolygon> polygons;

  /// Parses a GeoJSON geometry object.
  ///
  /// Returns null for `null` (NWS sends that for alerts defined by zones
  /// rather than a drawn polygon), for any other geometry type, and for a
  /// geometry with no usable positions. Positions that are not a pair of
  /// numbers are skipped; any third (altitude) value is ignored.
  static GeoArea? fromGeoJson(Object? geometry) {
    if (geometry is! Map) return null;
    final coordinates = geometry['coordinates'];
    switch (geometry['type']) {
      case 'Polygon':
        final polygon = _polygon(coordinates);
        if (polygon == null) return null;
        return GeoArea(
          type: GeoAreaType.polygon,
          polygons: List<GeoPolygon>.unmodifiable(<GeoPolygon>[polygon]),
        );
      case 'MultiPolygon':
        if (coordinates is! List) return null;
        final polygons = coordinates
            .map(_polygon)
            .whereType<GeoPolygon>()
            .toList(growable: false);
        if (polygons.isEmpty) return null;
        return GeoArea(
          type: GeoAreaType.multiPolygon,
          polygons: List<GeoPolygon>.unmodifiable(polygons),
        );
      default:
        return null;
    }
  }

  static GeoPolygon? _polygon(Object? rings) {
    if (rings is! List) return null;
    final parsed = <List<GeoPoint>>[];
    for (final ring in rings) {
      if (ring is! List) continue;
      final points = <GeoPoint>[];
      for (final position in ring) {
        if (position is! List || position.length < 2) continue;
        final lon = position[0];
        final lat = position[1];
        if (lon is! num || lat is! num) continue;
        points.add(GeoPoint(lat.toDouble(), lon.toDouble()));
      }
      if (points.isNotEmpty) {
        parsed.add(List<GeoPoint>.unmodifiable(points));
      }
    }
    if (parsed.isEmpty) return null;
    return GeoPolygon(List<List<GeoPoint>>.unmodifiable(parsed));
  }

  /// Writes this back out as a GeoJSON geometry object, `[lon, lat]`
  /// order.
  Map<String, dynamic> toGeoJson() {
    List<dynamic> polygon(GeoPolygon p) => p.rings
        .map((List<GeoPoint> ring) => ring
            .map((GeoPoint point) => <double>[point.lon, point.lat])
            .toList())
        .toList();

    return <String, dynamic>{
      'type': type == GeoAreaType.polygon ? 'Polygon' : 'MultiPolygon',
      'coordinates': type == GeoAreaType.polygon
          ? (polygons.isEmpty ? <dynamic>[] : polygon(polygons.first))
          : polygons.map(polygon).toList(),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is GeoArea &&
      other.type == type &&
      deepEquals(other.polygons, polygons);

  @override
  int get hashCode => Object.hash(type, deepHash(polygons));

  @override
  String toString() => 'GeoArea(${type.name}, ${polygons.length} polygon(s))';
}
