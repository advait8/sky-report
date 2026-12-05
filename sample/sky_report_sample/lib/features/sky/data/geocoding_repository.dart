/// City name to coordinates, via Nominatim.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models/place.dart';

/// Raised when a place search fails.
class GeocodingException implements Exception {
  /// Creates a [GeocodingException].
  const GeocodingException(this.message, {this.isOffline = false});

  /// Human-readable reason.
  final String message;

  /// Whether this looked like a connectivity problem.
  final bool isOffline;

  @override
  String toString() => 'GeocodingException: $message';
}

/// Looks up places by name.
abstract class GeocodingRepository {
  /// Returns places matching [query], best match first. Empty if none.
  Future<List<Place>> search(String query);
}

/// A [GeocodingRepository] backed by OpenStreetMap's Nominatim.
///
/// Nominatim is free and needs no key, but its usage policy caps callers
/// at one request per second and forbids heavy use. That is fine for a
/// sample; a production app should use a paid provider or self-host.
/// The screen debounces input so typing does not generate a request per
/// keystroke.
class NominatimGeocodingRepository implements GeocodingRepository {
  /// Creates a [NominatimGeocodingRepository].
  ///
  /// [userAgent] must identify the application and give a contact
  /// address, which Nominatim's policy requires.
  NominatimGeocodingRepository({
    required String userAgent,
    http.Client? httpClient,
    Uri? baseUri,
    this.timeout = const Duration(seconds: 10),
    this.limit = 6,
  })  : _userAgent = userAgent,
        _http = httpClient ?? http.Client(),
        _baseUri = baseUri ??
            Uri.parse('https://nominatim.openstreetmap.org/search');

  final String _userAgent;
  final http.Client _http;
  final Uri _baseUri;

  /// Per-request timeout.
  final Duration timeout;

  /// Maximum number of matches to return.
  final int limit;

  @override
  Future<List<Place>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <Place>[];

    final uri = _baseUri.replace(queryParameters: <String, String>{
      'q': trimmed,
      'format': 'jsonv2',
      'addressdetails': '1',
      'limit': '$limit',
    });

    final http.Response response;
    try {
      response = await _http.get(uri, headers: <String, String>{
        'User-Agent': _userAgent,
        'Accept': 'application/json',
      }).timeout(timeout);
    } on TimeoutException {
      throw const GeocodingException('Place search timed out',
          isOffline: true);
    } on http.ClientException catch (e) {
      throw GeocodingException(e.message, isOffline: true);
    }

    if (response.statusCode == 403) {
      // Nominatim blocks callers whose User-Agent has no real contact
      // address, including obvious placeholders like `example.com`.
      // "HTTP 403" alone sends people hunting for a network fault.
      throw const GeocodingException(
        'Place search was refused. Nominatim requires a User-Agent with a '
        'real contact address; placeholder addresses are rejected.',
      );
    }
    if (response.statusCode == 429) {
      throw const GeocodingException(
        'Too many place searches. Nominatim allows about one per second.',
      );
    }
    if (response.statusCode != 200) {
      throw GeocodingException(
        'Place search failed (HTTP ${response.statusCode})',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GeocodingException('Place search returned invalid data');
    }
    if (decoded is! List) return const <Place>[];

    final places = <Place>[];
    for (final entry in decoded) {
      final place = _parse(entry);
      if (place != null) places.add(place);
    }
    return _dedupe(places);
  }

  Place? _parse(Object? entry) {
    if (entry is! Map<String, dynamic>) return null;

    final latitude = double.tryParse('${entry['lat']}');
    final longitude = double.tryParse('${entry['lon']}');
    if (latitude == null || longitude == null) return null;

    final address = entry['address'];
    final addressMap =
        address is Map<String, dynamic> ? address : <String, dynamic>{};

    final name = _string(entry['name']) ??
        _string(entry['display_name'])?.split(',').first;
    if (name == null) return null;

    return Place(
      name: name,
      // Nominatim labels the top-level division differently by country:
      // `state` for most, `territory` or `province` elsewhere.
      admin: _string(addressMap['state']) ??
          _string(addressMap['territory']) ??
          _string(addressMap['province']) ??
          _string(addressMap['region']),
      country: _string(addressMap['country']),
      kind: _string(entry['addresstype']) ?? _string(entry['type']),
      latitude: latitude,
      longitude: longitude,
    );
  }

  /// Drops results that would read identically in the picker.
  ///
  /// A search for a town often returns the town, its municipality and its
  /// administrative boundary at nearly the same point; showing three
  /// identical-looking rows makes the user choose at random.
  List<Place> _dedupe(List<Place> places) {
    final seen = <String>{};
    final unique = <Place>[];
    for (final place in places) {
      if (seen.add(place.qualifiedLabel.toLowerCase())) unique.add(place);
    }
    return unique;
  }

  static String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Releases the HTTP client.
  void close() => _http.close();
}
