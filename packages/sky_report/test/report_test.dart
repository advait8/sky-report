/// End-to-end report assembly: partial failure, staleness, and the
/// guarantee that sun data survives anything the network does.
library;

import 'package:sky_report/sky_report.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

Sky skyFor(
  FakeNws fake, {
  TestClock? clock,
  SkyCache? cache,
}) =>
    Sky(
      userAgent: 'sky_report-test/1.0 (test@example.gov)',
      httpClient: fake.client,
      cache: cache ?? SkyCache.memory(),
      clock: (clock ?? TestClock(recordedAt)).call,
      retryDelay: Duration.zero,
    );

void main() {
  group('happy path', () {
    test('assembles sun and weather for Denver', () async {
      final fake = FakeNws('denver');
      final report = await skyFor(fake)
          .report(SkyLocation(lat: 39.74, lon: -104.99, name: 'Denver'));

      expect(report.weather.status, WeatherStatus.fresh);
      expect(report.weather.error, isNull);
      expect(report.weather.current, isNotNull);
      expect(report.weather.current!.temperatureF, closeTo(42.8, 0.01));
      expect(report.weather.hourly, isNotEmpty);
      expect(report.weather.daily, isNotEmpty);
      expect(report.location.timeZone, 'America/Denver');
      expect(report.sun.kind, SunDayKind.normal);
      expect(report.generatedAt.isUtc, isTrue);
    });

    test('fills the location name from NWS when none was given', () async {
      final fake = FakeNws('denver');
      final report =
          await skyFor(fake).report(SkyLocation(lat: 39.74, lon: -104.99));

      expect(report.location.name, isNotNull);
      expect(report.location.name, isNotEmpty);
    });

    test('runs the four follow-up calls concurrently', () async {
      final fake = FakeNws('denver');
      await skyFor(fake).report(SkyLocation(lat: 39.74, lon: -104.99));

      // /points must resolve first; everything else depends on its URLs.
      expect(fake.requests.first.url.path, startsWith('/points/'));
      expect(fake.countFor('/forecast'), greaterThanOrEqualTo(2));
      expect(fake.countFor('/alerts'), 1);
      expect(fake.countFor('/stations'), greaterThanOrEqualTo(1));
    });

    test('toLocal renders in the location zone, not the device zone', () async {
      final fake = FakeNws('adak');
      final report = await skyFor(fake)
          .report(SkyLocation(lat: 51.88, lon: -176.65, name: 'Adak'));

      expect(report.timeZone, 'America/Adak');
      final noon = report.sun.solarNoon!;
      expect(report.toLocal(noon).hour, 13);
    });
  });

  group('degradation', () {
    test('a 404 from /points leaves sun data intact', () async {
      final fake = FakeNws('denver')
        ..queue('/points/', <FakeResponse>[const FakeResponse(404)]);

      final report = await skyFor(fake)
          .report(SkyLocation(lat: 48.86, lon: 2.35, name: 'Paris'));

      expect(report.weather.status, WeatherStatus.unavailable);
      expect(report.weather.error, isA<OutOfCoverageError>());
      expect(report.weather.current, isNull);
      expect(report.weather.hasData, isFalse);

      // The half that does not need the network is still there.
      expect(report.sun.sunrise, isNotNull);
      expect(report.sun.sunset, isNotNull);
      expect(report.sun.dayLength, greaterThan(Duration.zero));
    });

    test('the moon is there whatever happens to the weather', () async {
      final place = SkyLocation(lat: 39.74, lon: -104.99);
      final healthy = await skyFor(FakeNws('denver')).report(place);
      final failing = await skyFor(
        FakeNws('denver')
          ..queue('/points/', <FakeResponse>[const FakeResponse(404)]),
      ).report(place);

      expect(healthy.weather.status, WeatherStatus.fresh);
      expect(failing.weather.status, WeatherStatus.unavailable);
      expect(failing.weather.error, isA<OutOfCoverageError>());
      expect(healthy.moon, isNotNull);
      expect(failing.moon, healthy.moon);
      expect(healthy.moon!.date, healthy.sun.date);
      expect(healthy.moon!.instant, healthy.generatedAt);
    });

    test('a report round-trips its moon, and 0.2.0 JSON still decodes',
        () async {
      final report = await skyFor(FakeNws('denver'))
          .report(SkyLocation(lat: 39.74, lon: -104.99));
      final json = report.toJson();
      expect(SkyReport.fromJson(json).moon, report.moon);

      json.remove('moon'); // what 0.2.0 wrote
      final old = SkyReport.fromJson(json);
      expect(old.moon, isNull);
      expect(old.sun, report.sun);
    });

    test('American Samoa gets sun data and no weather', () async {
      final fake = FakeNws('pagopago');
      final report = await skyFor(fake)
          .report(SkyLocation(lat: -14.28, lon: -170.70, name: 'Pago Pago'));

      expect(report.weather.status, WeatherStatus.unavailable);
      expect(report.weather.error, isA<OutOfCoverageError>());
      // The zone still comes through, because /points answered.
      expect(report.location.timeZone, 'Pacific/Pago_Pago');
      expect(report.sun.kind, SunDayKind.normal);
    });

    test('one failing call does not suppress the others', () async {
      final fake = FakeNws('denver')..offlinePaths.add('/forecast/hourly');

      final report =
          await skyFor(fake).report(SkyLocation(lat: 39.74, lon: -104.99));

      // Hourly failed, but the rest came back.
      expect(report.weather.hourly, isEmpty);
      expect(report.weather.daily, isNotEmpty);
      expect(report.weather.current, isNotNull);
      expect(report.weather.status, WeatherStatus.fresh);
      // ...and the failure is still reported for diagnostics.
      expect(report.weather.error, isNotNull);
    });

    test('alerts survive a forecast outage', () async {
      final fake = FakeNws('miami')..offlinePaths.add('/forecast');

      final report =
          await skyFor(fake).report(SkyLocation(lat: 25.76, lon: -80.19));

      expect(report.weather.daily, isEmpty);
      expect(report.weather.hourly, isEmpty);
      expect(report.weather.alerts, hasLength(1));
      expect(report.weather.alerts.single.event, 'Rip Current Statement');
    });

    test('every sub-request failing yields unavailable', () async {
      final cache = SkyCache.memory();
      final clock = TestClock(recordedAt);
      final fake = FakeNws('denver');
      final sky = skyFor(fake, clock: clock, cache: cache);
      final location = SkyLocation(lat: 39.74, lon: -104.99);

      await sky.report(location); // prime the cache, including /points

      // /points stays fresh for seven days, so it still resolves; every
      // downstream call fails and every cached body is past the 12-hour
      // stale window.
      clock.advance(const Duration(hours: 13));
      fake.offline = true;

      final report = await sky.report(location);
      expect(report.weather.status, WeatherStatus.unavailable);
      expect(report.weather.hasData, isFalse);
      expect(report.sun.sunrise, isNotNull);
    });
  });

  group('staleness', () {
    test('a three-hour-old cache is served as stale', () async {
      final cache = SkyCache.memory();
      final clock = TestClock(recordedAt);
      final fake = FakeNws('denver');
      final sky = skyFor(fake, clock: clock, cache: cache);
      final location = SkyLocation(lat: 39.74, lon: -104.99);

      final fresh = await sky.report(location);
      expect(fresh.weather.status, WeatherStatus.fresh);

      clock.advance(const Duration(hours: 3));
      fake.offline = true;

      final stale = await sky.report(location);
      expect(stale.weather.status, WeatherStatus.stale);
      expect(stale.weather.daily, isNotEmpty);
      expect(stale.weather.current, isNotNull);
      // fetchedAt reports when the data was really retrieved, which is
      // the number a staleness badge needs.
      expect(stale.weather.fetchedAt.isBefore(clock.now), isTrue);
      expect(
        clock.now.difference(stale.weather.fetchedAt),
        greaterThanOrEqualTo(const Duration(hours: 3)),
      );
    });

    test('a thirteen-hour-old cache is past use', () async {
      final cache = SkyCache.memory();
      final clock = TestClock(recordedAt);
      final fake = FakeNws('denver');
      final sky = skyFor(fake, clock: clock, cache: cache);
      final location = SkyLocation(lat: 39.74, lon: -104.99);

      await sky.report(location);
      clock.advance(const Duration(hours: 13));
      fake.offline = true;

      final report = await sky.report(location);
      expect(report.weather.status, WeatherStatus.unavailable);
    });

    test('the stale boundary sits at twelve hours', () async {
      Future<WeatherStatus> statusAfter(Duration gap) async {
        final clock = TestClock(recordedAt);
        final fake = FakeNws('denver');
        final sky = skyFor(fake, clock: clock, cache: SkyCache.memory());
        final location = SkyLocation(lat: 39.74, lon: -104.99);

        await sky.report(location);
        clock.advance(gap);
        fake.offline = true;
        return (await sky.report(location)).weather.status;
      }

      expect(await statusAfter(const Duration(hours: 11, minutes: 59)),
          WeatherStatus.stale);
      expect(await statusAfter(const Duration(hours: 12, minutes: 1)),
          WeatherStatus.unavailable);
    });
  });

  group('pieces', () {
    test('sunFor works offline and makes no requests', () {
      final fake = FakeNws('fairbanks');
      final sun = skyFor(fake).sunFor(
        SkyLocation(lat: 64.84, lon: -147.72),
        DateTime.utc(2026, 12, 21),
      );

      expect(sun.kind, SunDayKind.normal);
      expect(fake.requests, isEmpty);
    });

    test('sunFor defaults to today at the location', () {
      final fake = FakeNws('fairbanks');
      final sun = skyFor(fake).sunFor(SkyLocation(lat: 64.84, lon: -147.72));

      // recordedAt is 2026-12-05T01:00Z, which is still 4 December in
      // Alaska.
      expect(sun.date, DateTime.utc(2026, 12, 4));
    });

    test('weatherFor returns weather without sun data', () async {
      final fake = FakeNws('chicago');
      final weather =
          await skyFor(fake).weatherFor(SkyLocation(lat: 41.88, lon: -87.63));

      expect(weather.status, WeatherStatus.fresh);
      expect(weather.daily, isNotEmpty);
      expect(fake.countFor('/points/'), 1);
    });

    test('weatherFor degrades rather than throwing', () async {
      final fake = FakeNws('denver')..offline = true;
      final weather =
          await skyFor(fake).weatherFor(SkyLocation(lat: 39.74, lon: -104.99));

      expect(weather.status, WeatherStatus.unavailable);
      expect(weather.error, isNotNull);
    });
  });

  group('across the country', () {
    test('produces a report for every recorded town', () async {
      for (final entry in recordedTowns.entries) {
        final (lat, lon) = entry.value;
        final fake = FakeNws(entry.key);
        final report = await skyFor(fake)
            .report(SkyLocation(lat: lat, lon: lon, name: entry.key));

        expect(report.sun, isNotNull, reason: entry.key);
        expect(report.location.timeZone, isNotNull, reason: entry.key);
        expect(report.generatedAt.isUtc, isTrue, reason: entry.key);

        // Pago Pago is the one point with no forecast grid.
        if (entry.key == 'pagopago') {
          expect(report.weather.status, WeatherStatus.unavailable,
              reason: entry.key);
        } else {
          expect(report.weather.daily, isNotEmpty, reason: entry.key);
        }
      }
    });

    test('covers every distinct US time zone in the fixture set', () async {
      final zones = <String>{};
      for (final entry in recordedTowns.entries) {
        final (lat, lon) = entry.value;
        final fake = FakeNws(entry.key);
        final report =
            await skyFor(fake).report(SkyLocation(lat: lat, lon: lon));
        zones.add(report.timeZone);
      }

      expect(
        zones,
        containsAll(<String>[
          'America/Adak',
          'America/Anchorage',
          'America/Los_Angeles',
          'America/Denver',
          'America/Phoenix',
          'America/Chicago',
          'America/New_York',
          'America/Puerto_Rico',
          'Pacific/Honolulu',
          'Pacific/Guam',
          'Pacific/Pago_Pago',
        ]),
      );
    });
  });

  group('serialisation', () {
    test('a report round-trips through JSON', () async {
      final fake = FakeNws('miami');
      final report = await skyFor(fake)
          .report(SkyLocation(lat: 25.76, lon: -80.19, name: 'Miami'));

      final restored = SkyReport.fromJson(report.toJson());

      expect(restored.location, report.location);
      expect(restored.sun, report.sun);
      expect(restored.generatedAt, report.generatedAt);
      expect(restored.weather.status, report.weather.status);
      expect(restored.weather.current, report.weather.current);
      expect(restored.weather.daily.length, report.weather.daily.length);
      expect(restored.weather.alerts, report.weather.alerts);
      expect(restored.timeZone, report.timeZone);
    });

    test('a polar-night day round-trips', () {
      final fake = FakeNws('utqiagvik');
      final sun = skyFor(fake).sunFor(
        SkyLocation(lat: 71.29, lon: -156.79),
        DateTime.utc(2026, 12, 4),
      );

      final restored = SunDay.fromJson(sun.toJson());
      expect(restored, sun);
      expect(restored.kind, SunDayKind.polarNight);
      expect(restored.nextSunrise, sun.nextSunrise);
    });
  });
}
