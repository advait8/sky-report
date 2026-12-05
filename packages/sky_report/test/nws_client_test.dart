/// Transport behaviour: headers, coordinate rounding, retry, caching and
/// the degradation path from fresh to stale to unavailable.
library;

import 'package:sky_report/sky_report.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

NwsClient clientFor(
  FakeNws fake, {
  TestClock? clock,
  SkyCache? cache,
}) =>
    NwsClient(
      userAgent: 'sky_report-test/1.0 (test@example.gov)',
      httpClient: fake.client,
      cache: cache ?? SkyCache.memory(),
      clock: (clock ?? TestClock(recordedAt)).call,
      retryDelay: Duration.zero,
    );

void main() {
  group('request construction', () {
    test('sends User-Agent and Accept on every request', () async {
      final fake = FakeNws('denver');
      final sky = Sky(
        userAgent: 'sky_report-test/1.0 (test@example.gov)',
        httpClient: fake.client,
        clock: TestClock(recordedAt).call,
        retryDelay: Duration.zero,
      );

      await sky.report(SkyLocation(lat: 39.7392, lon: -104.9903));

      expect(fake.requests, isNotEmpty);
      for (final request in fake.requests) {
        expect(request.headers['User-Agent'],
            'sky_report-test/1.0 (test@example.gov)',
            reason: '${request.url.path} is missing a User-Agent');
        expect(request.headers['Accept'], 'application/geo+json',
            reason: '${request.url.path} is missing an Accept header');
      }
    });

    test('rounds coordinates to two decimals in the request URL', () async {
      final fake = FakeNws('denver');
      final client = clientFor(fake);

      // A precise fix must never leave the process.
      await client.points(SkyLocation(lat: 39.73915312, lon: -104.99038471));

      final request = fake.firstFor('/points/');
      expect(request, isNotNull);
      expect(request!.url.path, '/points/39.74,-104.99');
      expect(request.url.toString(), isNot(contains('39.7391')));
    });

    test('rounds coordinates in the alerts query too', () async {
      final fake = FakeNws('denver');
      final client = clientFor(fake);

      await client.alerts(SkyLocation(lat: 39.73915312, lon: -104.99038471));

      final request = fake.firstFor('/alerts/active');
      expect(request!.url.queryParameters['point'], '39.74,-104.99');
    });

    test('coordinate rounding is symmetric about zero', () {
      // Rounding must not drift east or north: a point and its mirror
      // image should land the same distance from the origin.
      for (final value in <double>[0.045, 1.234, 64.8378, 71.2906, 0.005]) {
        final positive = SkyLocation(lat: value, lon: value);
        final negative = SkyLocation(lat: -value, lon: -value);
        expect(negative.lat, -positive.lat, reason: 'lat $value');
        expect(negative.lon, -positive.lon, reason: 'lon $value');
      }
      // Longitudes beyond ±90 are valid too, and must stay symmetric.
      for (final value in <double>[147.7164, 176.65, 179.995]) {
        expect(SkyLocation(lat: 0, lon: -value).lon,
            -SkyLocation(lat: 0, lon: value).lon,
            reason: 'lon $value');
      }
      expect(SkyLocation(lat: 0.0, lon: 0.0).coordinateKey, '0.00,0.00');
    });

    test('coordinates are rounded to about a kilometre, not truncated', () {
      expect(SkyLocation(lat: 64.8378, lon: -147.7164).coordinateKey,
          '64.84,-147.72');
      expect(SkyLocation(lat: 71.2906, lon: -156.7886).coordinateKey,
          '71.29,-156.79');
    });

    test('an empty user agent is rejected', () {
      expect(
        () => NwsClient(userAgent: '   '),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => Sky(userAgent: ''),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('non-finite and out-of-range coordinates are rejected', () {
      expect(() => SkyLocation(lat: double.nan, lon: 0),
          throwsA(isA<ArgumentError>()));
      expect(() => SkyLocation(lat: 91, lon: 0),
          throwsA(isA<ArgumentError>()));
      expect(() => SkyLocation(lat: 0, lon: 181),
          throwsA(isA<ArgumentError>()));
    });
  });

  group('retry', () {
    test('retries once after a 503 and then succeeds', () async {
      final fake = FakeNws('denver')
        ..queue('/forecast', <FakeResponse>[
          const FakeResponse(503, body: '{"status":503}'),
          FakeResponse.fixture('denver_forecast'),
        ]);
      final client = clientFor(fake);

      final result = await client.forecast(
        'https://api.weather.gov/gridpoints/BOU/63,62/forecast',
        cacheKey: 'daily:test',
      );

      expect(result.value, isNotEmpty);
      expect(fake.countFor('/forecast'), 2, reason: 'one retry, not more');
    });

    test('gives up after a second 5xx', () async {
      final fake = FakeNws('denver')
        ..queue('/forecast', <FakeResponse>[
          const FakeResponse(500),
          const FakeResponse(500),
        ]);
      final client = clientFor(fake);

      await expectLater(
        client.forecast(
          'https://api.weather.gov/gridpoints/BOU/63,62/forecast',
          cacheKey: 'daily:test',
        ),
        throwsA(isA<HttpStatusError>()
            .having((HttpStatusError e) => e.statusCode, 'statusCode', 500)),
      );
      expect(fake.countFor('/forecast'), 2);
    });

    test('never retries a 4xx', () async {
      final fake = FakeNws('denver')
        ..queue('/forecast', <FakeResponse>[
          const FakeResponse(400),
          FakeResponse.fixture('denver_forecast'),
        ]);
      final client = clientFor(fake);

      await expectLater(
        client.forecast(
          'https://api.weather.gov/gridpoints/BOU/63,62/forecast',
          cacheKey: 'daily:test',
        ),
        throwsA(isA<HttpStatusError>()),
      );
      // Retrying a bad request just spends someone's rate limit.
      expect(fake.countFor('/forecast'), 1);
    });

    test('retries once after a transport failure', () async {
      final fake = FakeNws('denver')..offline = true;
      final client = clientFor(fake);

      // The fake throws a ClientException while offline; one retry and
      // then a reported failure is the expected shape.
      await expectLater(
        client.alerts(SkyLocation(lat: 39.74, lon: -104.99)),
        throwsA(isA<NetworkError>()),
      );
      expect(fake.countFor('/alerts'), 2);
    });
  });

  group('coverage', () {
    test('a 404 from /points means out of coverage', () async {
      final fake = FakeNws('denver')
        ..queue('/points/', <FakeResponse>[
          const FakeResponse(404, body: '{"status":404}'),
        ]);
      final client = clientFor(fake);

      await expectLater(
        client.points(SkyLocation(lat: 48.86, lon: 2.35)),
        throwsA(isA<OutOfCoverageError>()),
      );
    });

    test('a 200 with a null grid also means out of coverage', () async {
      // American Samoa. HTTP 200, every grid field null.
      final fake = FakeNws('pagopago');
      final client = clientFor(fake);

      await expectLater(
        client.points(SkyLocation(lat: -14.28, lon: -170.70)),
        throwsA(isA<OutOfCoverageError>()),
      );
    });

    test('a 404 is not replayed from cache', () async {
      // A 404 on /points is a definitive answer, not a transient blip, so
      // serving an older success over it would be wrong.
      final cache = SkyCache.memory();
      final fake = FakeNws('denver');
      final clock = TestClock(recordedAt);
      final client = clientFor(fake, clock: clock, cache: cache);
      final location = SkyLocation(lat: 39.74, lon: -104.99);

      await client.points(location);

      clock.advance(const Duration(days: 8)); // past the 7-day points TTL
      fake.queue('/points/', <FakeResponse>[const FakeResponse(404)]);

      await expectLater(
        client.points(location),
        throwsA(isA<OutOfCoverageError>()),
      );
    });
  });

  group('caching', () {
    test('a fresh cache entry avoids a second request', () async {
      final cache = SkyCache.memory();
      final fake = FakeNws('denver');
      final clock = TestClock(recordedAt);
      final client = clientFor(fake, clock: clock, cache: cache);
      final location = SkyLocation(lat: 39.74, lon: -104.99);

      await client.alerts(location);
      clock.advance(const Duration(minutes: 2)); // alerts TTL is 5 minutes
      await client.alerts(location);

      expect(fake.countFor('/alerts'), 1);
    });

    test('an expired entry triggers a refetch', () async {
      final cache = SkyCache.memory();
      final fake = FakeNws('denver');
      final clock = TestClock(recordedAt);
      final client = clientFor(fake, clock: clock, cache: cache);
      final location = SkyLocation(lat: 39.74, lon: -104.99);

      await client.alerts(location);
      clock.advance(const Duration(minutes: 6));
      await client.alerts(location);

      expect(fake.countFor('/alerts'), 2);
    });

    test('a shorter Cache-Control max-age is honoured', () async {
      final cache = SkyCache.memory();
      final fake = FakeNws('denver')
        ..queue('/alerts', <FakeResponse>[
          FakeResponse.fixture('denver_alerts',
              headers: <String, String>{'cache-control': 'max-age=30'}),
        ]);
      final clock = TestClock(recordedAt);
      final client = clientFor(fake, clock: clock, cache: cache);
      final location = SkyLocation(lat: 39.74, lon: -104.99);

      await client.alerts(location);
      // Inside our own 5-minute TTL but past the server's 30 seconds.
      clock.advance(const Duration(seconds: 45));
      await client.alerts(location);

      expect(fake.countFor('/alerts'), 2);
    });

    test('a longer Cache-Control max-age does not extend our TTL', () async {
      final cache = SkyCache.memory();
      final fake = FakeNws('denver')
        ..queue('/alerts', <FakeResponse>[
          FakeResponse.fixture('denver_alerts',
              headers: <String, String>{'cache-control': 'max-age=86400'}),
        ]);
      final clock = TestClock(recordedAt);
      final client = clientFor(fake, clock: clock, cache: cache);
      final location = SkyLocation(lat: 39.74, lon: -104.99);

      await client.alerts(location);
      clock.advance(const Duration(minutes: 6));
      await client.alerts(location);

      expect(fake.countFor('/alerts'), 2);
    });

    test('a cache that throws does not fail the request', () async {
      final fake = FakeNws('denver');
      final client = clientFor(fake, cache: _ExplodingCache());

      final result = await client.alerts(SkyLocation(lat: 39.74, lon: -104.99));
      expect(result.value, isEmpty);
    });
  });

  group('CachedEntry', () {
    test('freshness and expiry are independent', () {
      final entry = CachedEntry(
        key: 'k',
        payload: const <String, dynamic>{},
        storedAt: DateTime.utc(2026, 12, 5),
        freshFor: const Duration(minutes: 30),
      );

      expect(entry.isFresh(DateTime.utc(2026, 12, 5, 0, 10)), isTrue);
      expect(entry.isFresh(DateTime.utc(2026, 12, 5, 1)), isFalse);
      // Not fresh, but still young enough to serve as a stale fallback.
      expect(entry.isExpired(DateTime.utc(2026, 12, 5, 1)), isFalse);
      expect(entry.isExpired(DateTime.utc(2026, 12, 5, 13)), isTrue);
    });

    test('round-trips through JSON', () {
      final entry = CachedEntry(
        key: 'k',
        payload: const <String, dynamic>{'a': 1},
        storedAt: DateTime.utc(2026, 12, 5),
        freshFor: const Duration(minutes: 30),
      );

      final restored = CachedEntry.decode(entry.encode());
      expect(restored.key, entry.key);
      expect(restored.payload, entry.payload);
      expect(restored.storedAt, entry.storedAt);
      expect(restored.freshFor, entry.freshFor);
    });
  });
}

/// A cache whose every operation fails, to prove the client survives it.
class _ExplodingCache extends SkyCache {
  @override
  Future<CachedEntry?> get(String key) async => throw StateError('boom');

  @override
  Future<void> put(String key, CachedEntry entry) async =>
      throw StateError('boom');
}
