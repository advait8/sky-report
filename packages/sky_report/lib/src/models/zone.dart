/// NWS zones: references to them, and the zone itself.
library;

import 'geo.dart';

/// A pointer to an NWS zone, such as `forecast/AKZ795`.
///
/// Alerts and `/points` responses carry zones as URLs like
/// `https://api.weather.gov/zones/forecast/AKZ795`. The last path segment
/// is the zone id; the one before it is the zone type, which
/// `NwsClient.zone` needs to fetch it.
class NwsZoneRef {
  /// Creates an [NwsZoneRef].
  const NwsZoneRef({required this.type, required this.id});

  /// Parses a zone URL. Returns null if [url] does not end in
  /// `/zones/{type}/{id}`.
  static NwsZoneRef? fromUrl(String? url) {
    if (url == null) return null;
    final segments = Uri.tryParse(url.trim())
        ?.pathSegments
        .where((String s) => s.isNotEmpty)
        .toList(growable: false);
    if (segments == null || segments.length < 3) return null;
    final n = segments.length;
    if (segments[n - 3] != 'zones') return null;
    return NwsZoneRef(type: segments[n - 2], id: segments[n - 1]);
  }

  /// Zone type as NWS names it: `forecast`, `county`, `fire`, and so on.
  final String type;

  /// Zone id, e.g. `AKZ795` (a forecast zone) or `AKC180` (a county).
  final String id;

  /// The zone's URL under [base] (the NWS API by default).
  Uri url([Uri? base]) => (base ?? Uri.parse('https://api.weather.gov'))
      .resolve('/zones/$type/$id');

  /// JSON representation.
  Map<String, dynamic> toJson() => <String, dynamic>{'type': type, 'id': id};

  /// Rebuilds an [NwsZoneRef] from [json].
  factory NwsZoneRef.fromJson(Map<String, dynamic> json) => NwsZoneRef(
        type: json['type'] as String,
        id: json['id'] as String,
      );

  @override
  bool operator ==(Object other) =>
      other is NwsZoneRef && other.type == type && other.id == id;

  @override
  int get hashCode => Object.hash(type, id);

  @override
  String toString() => '$type/$id';
}

/// A zone from `GET /zones/{type}/{zoneId}`: its name and outline.
///
/// This is how an alert with no polygon of its own (most of them) gets a
/// shape on a map: fetch each of its affected zones and draw those.
class NwsZone {
  /// Creates an [NwsZone].
  const NwsZone({
    required this.id,
    required this.type,
    this.name,
    this.state,
    this.geometry,
  });

  /// Zone id, e.g. `AKZ795`.
  final String id;

  /// Zone type, e.g. `forecast`. This is the type it was requested as;
  /// the response's own `type` field says `public` for forecast zones.
  final String type;

  /// Human-readable name, e.g. `Pribilof Islands`.
  final String? name;

  /// Two-letter state or territory, e.g. `AK`.
  final String? state;

  /// The zone outline. Null if NWS did not send one.
  final GeoArea? geometry;

  /// This zone as a reference.
  NwsZoneRef get ref => NwsZoneRef(type: type, id: id);

  /// JSON representation, for caching.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': type,
        'name': name,
        'state': state,
        'geometry': geometry?.toGeoJson(),
      };

  /// Rebuilds an [NwsZone] from [json].
  factory NwsZone.fromJson(Map<String, dynamic> json) => NwsZone(
        id: json['id'] as String,
        type: json['type'] as String,
        name: json['name'] as String?,
        state: json['state'] as String?,
        geometry: GeoArea.fromGeoJson(json['geometry']),
      );

  @override
  bool operator ==(Object other) =>
      other is NwsZone &&
      other.id == id &&
      other.type == type &&
      other.name == name &&
      other.state == state &&
      other.geometry == geometry;

  @override
  int get hashCode => Object.hash(id, type, name, state, geometry);

  @override
  String toString() => 'NwsZone($type/$id ${name ?? ''})';
}
