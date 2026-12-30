/// Fixture loading and a fake `api.weather.gov`.
///
/// Every response here is a real payload recorded from NWS, on
/// 2026-12-04/05 for the towns and 2026-12-30 for the Alaska area, zone
/// and alert fixtures, and committed under `test/fixtures/`. Two alert
/// fixtures (`mixed_alerts`, `ak_area_alerts`) are hand-assembled from
/// real features; see `tool/README.md`. No test touches the network.
library;

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Directory holding the recorded payloads.
final Directory fixturesDir = Directory('test/fixtures');

/// Reads a fixture file as a string.
String fixtureString(String name) =>
    File('${fixturesDir.path}/$name.json').readAsStringSync();

/// Reads a fixture file as decoded JSON.
Map<String, dynamic> fixtureJson(String name) =>
    jsonDecode(fixtureString(name)) as Map<String, dynamic>;

/// The towns we have recorded payloads for, with their coordinates.
///
/// Spread across every US time zone, including the three that do not
/// observe DST and both sides of the antimeridian.
const Map<String, (double, double)> recordedTowns = <String, (double, double)>{
  'utqiagvik': (71.29, -156.79),
  'fairbanks': (64.84, -147.72),
  'adak': (51.88, -176.65),
  'seattle': (47.61, -122.33),
  'denver': (39.74, -104.99),
  'phoenix': (33.45, -112.07),
  'chicago': (41.88, -87.63),
  'newyork': (40.71, -74.01),
  'miami': (25.76, -80.19),
  'honolulu': (21.31, -157.86),
  'sanjuan': (18.47, -66.11),
  'guam': (13.44, 144.79),
  'pagopago': (-14.28, -170.70),
};

/// A canned response for the fake server to return.
class FakeResponse {
  /// Creates a [FakeResponse].
  const FakeResponse(this.statusCode, {this.body = '{}', this.headers});

  /// Returns a fixture body with status 200.
  factory FakeResponse.fixture(String name, {Map<String, String>? headers}) =>
      FakeResponse(200, body: fixtureString(name), headers: headers);

  /// HTTP status to return.
  final int statusCode;

  /// Response body.
  final String body;

  /// Extra response headers.
  final Map<String, String>? headers;
}

/// An in-process stand-in for `api.weather.gov`.
///
/// Routes requests to recorded fixtures for [town], records every request
/// so tests can assert on URLs and headers, and lets a test queue failures
/// for a given endpoint to exercise retry and degradation paths.
class FakeNws {
  /// Creates a fake server backed by [town]'s recorded payloads.
  FakeNws(this.town);

  /// Which town's fixtures to serve.
  final String town;

  /// Every request received, in order.
  final List<http.Request> requests = <http.Request>[];

  /// Queued responses keyed by a substring of the request path. Each entry
  /// is consumed once, so `[503, 200]` models "fails once, then works".
  final Map<String, List<FakeResponse>> queued = <String, List<FakeResponse>>{};

  /// Paths that should always fail with a transport error.
  final Set<String> offlinePaths = <String>{};

  /// When true, every request fails as if the device had no network.
  bool offline = false;

  /// Queues [responses] for the next requests whose path contains [match].
  void queue(String match, List<FakeResponse> responses) {
    queued.putIfAbsent(match, () => <FakeResponse>[]).addAll(responses);
  }

  /// Number of requests whose path contains [match].
  int countFor(String match) =>
      requests.where((http.Request r) => r.url.path.contains(match)).length;

  /// The first request whose path contains [match], or null.
  http.Request? firstFor(String match) {
    for (final request in requests) {
      if (request.url.path.contains(match)) return request;
    }
    return null;
  }

  /// The HTTP client to hand to `Sky` or `NwsClient`.
  http.Client get client => MockClient((http.Request request) async {
        requests.add(request);
        final path = request.url.path;

        if (offline || offlinePaths.any(path.contains)) {
          throw http.ClientException('No internet connection', request.url);
        }

        for (final entry in queued.entries) {
          if (path.contains(entry.key) && entry.value.isNotEmpty) {
            final response = entry.value.removeAt(0);
            return _utf8Response(
              response.body,
              response.statusCode,
              response.headers,
            );
          }
        }

        final name = _fixtureFor(request.url);
        if (name == null) {
          return _utf8Response('{"status":404,"detail":"no fixture"}', 404);
        }
        return _utf8Response(fixtureString(name), 200);
      });

  /// Builds a response whose body is encoded as UTF-8.
  ///
  /// `http.Response(String, ...)` encodes as Latin-1, which cannot
  /// represent the `ġ` in "Utqiaġvik" and throws. Real NWS responses are
  /// UTF-8, so the fake has to be too.
  static http.Response _utf8Response(
    String body,
    int statusCode, [
    Map<String, String>? headers,
  ]) =>
      http.Response.bytes(
        utf8.encode(body),
        statusCode,
        headers: <String, String>{
          'content-type': 'application/geo+json; charset=utf-8',
          ...?headers,
        },
      );

  /// Maps a request URL onto a recorded fixture name.
  String? _fixtureFor(Uri url) {
    final path = url.path;

    if (path.startsWith('/points/')) return '${town}_points';
    final area = url.queryParameters['area'];
    if (path.startsWith('/alerts/active') && area != null) {
      return _existing('${area.toLowerCase()}_area_alerts');
    }
    if (path.startsWith('/alerts/active')) return '${town}_alerts';

    final zone = RegExp(r'^/zones/([^/]+)/([^/]+)$').firstMatch(path);
    if (zone != null) {
      return _existing('zone_${zone.group(1)}_${zone.group(2)}');
    }
    if (path.endsWith('/forecast/hourly')) return '${town}_forecast_hourly';
    if (path.endsWith('/forecast')) return '${town}_forecast';
    if (path.endsWith('/stations')) return '${town}_stations';

    final observation =
        RegExp(r'^/stations/([^/]+)/observations/latest$').firstMatch(path);
    if (observation != null) {
      return observationFixtureFor(town, observation.group(1)!);
    }
    return null;
  }

  /// [name] if a fixture by that name exists, so a missing one is a 404
  /// rather than a crash.
  static String? _existing(String name) =>
      File('${fixturesDir.path}/$name.json').existsSync() ? name : null;

  /// Finds the recorded observation fixture for a station, if any.
  ///
  /// Files are named `<town>_obs<n>_<stationId>.json`, so the station id
  /// has to be matched rather than assumed from position.
  static String? observationFixtureFor(String town, String stationId) {
    final match = fixturesDir
        .listSync()
        .whereType<File>()
        .map((File f) => f.uri.pathSegments.last.replaceAll('.json', ''))
        .where((String n) =>
            n.startsWith('${town}_obs') && n.endsWith('_$stationId'))
        .firstOrNull;
    return match;
  }
}

/// A clock that stays put until a test moves it.
class TestClock {
  /// Creates a clock reading [now].
  TestClock(this.now);

  /// The current instant, in UTC.
  DateTime now;

  /// Advances the clock by [duration].
  void advance(Duration duration) => now = now.add(duration);

  /// The callable to pass as `clock:`.
  DateTime call() => now.toUtc();
}

/// The instant the fixtures were recorded, so observation ages in tests
/// are the ages they really had.
final DateTime recordedAt = DateTime.utc(2026, 12, 5, 1, 0);
