/// Time zone resolution, including the two points where NWS is wrong.
library;

import 'package:sky_report/sky_report.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('NWS values that need correcting', () {
    test('Adak is Hawaii-Aleutian, not Alaska', () {
      // NWS reports America/Anchorage for this point. Adak sits at
      // 176.65°W, well west of the 169°30′W boundary, and keeps
      // Hawaii-Aleutian time. Trusting NWS puts every time an hour off.
      expect(parsePoints(fixtureJson('adak_points')).timeZone,
          'America/Anchorage');

      expect(
        resolveTimeZone(
          lat: 51.88,
          lon: -176.65,
          nwsTimeZone: 'America/Anchorage',
        ),
        'America/Adak',
      );
    });

    test('San Juan is AST year round, not Eastern', () {
      // NWS reports America/New_York for San Juan. Puerto Rico does not
      // observe DST, so that value is right in summer and an hour off all
      // winter — a bug that would only appear seasonally.
      expect(parsePoints(fixtureJson('sanjuan_points')).timeZone,
          'America/New_York');

      expect(
        resolveTimeZone(
          lat: 18.47,
          lon: -66.11,
          nwsTimeZone: 'America/New_York',
        ),
        'America/Puerto_Rico',
      );
    });

    test('the San Juan correction matters in winter', () {
      final instant = DateTime.utc(2026, 12, 5, 2);
      final corrected = toZone(instant, 'America/Puerto_Rico');
      final uncorrected = toZone(instant, 'America/New_York');

      expect(corrected.hour, 22);
      expect(uncorrected.hour, 21);
      expect(corrected.hour - uncorrected.hour, 1);
    });

    test('correct NWS values are passed through unchanged', () {
      for (final town in <String>[
        'fairbanks',
        'seattle',
        'denver',
        'phoenix',
        'chicago',
        'newyork',
        'miami',
        'honolulu',
        'guam',
      ]) {
        final reported = parsePoints(fixtureJson('${town}_points')).timeZone;
        final (lat, lon) = recordedTowns[town]!;
        expect(
          resolveTimeZone(lat: lat, lon: lon, nwsTimeZone: reported),
          reported,
          reason: '$town should keep the NWS value',
        );
      }
    });
  });

  group('fallback when NWS gives nothing', () {
    test('falls back to a longitude rule across Alaska', () {
      expect(resolveTimeZone(lat: 64.84, lon: -147.72), 'America/Anchorage');
      expect(resolveTimeZone(lat: 51.88, lon: -176.65), 'America/Adak');
      // Either side of the 169°30′W boundary.
      expect(resolveTimeZone(lat: 52.0, lon: -169.4), 'America/Anchorage');
      expect(resolveTimeZone(lat: 52.0, lon: -169.6), 'America/Adak');
    });

    test('falls back across the rest of the country', () {
      expect(resolveTimeZone(lat: 47.61, lon: -122.33), 'America/Los_Angeles');
      expect(resolveTimeZone(lat: 39.74, lon: -104.99), 'America/Denver');
      expect(resolveTimeZone(lat: 41.88, lon: -87.63), 'America/Chicago');
      expect(resolveTimeZone(lat: 40.71, lon: -74.01), 'America/New_York');
      expect(resolveTimeZone(lat: 21.31, lon: -157.86), 'Pacific/Honolulu');
      expect(resolveTimeZone(lat: 13.44, lon: 144.79), 'Pacific/Guam');
      expect(resolveTimeZone(lat: -14.28, lon: -170.70), 'Pacific/Pago_Pago');
    });

    test('an unknown zone name is not trusted', () {
      expect(
        resolveTimeZone(
          lat: 39.74,
          lon: -104.99,
          nwsTimeZone: 'Mars/Olympus_Mons',
        ),
        'America/Denver',
      );
      expect(
        resolveTimeZone(lat: 39.74, lon: -104.99, nwsTimeZone: '  '),
        'America/Denver',
      );
    });
  });

  group('local day boundaries', () {
    test('a local day starts at local midnight, not UTC midnight', () {
      final start = startOfLocalDayUtc(
        year: 2026,
        month: 12,
        day: 5,
        zone: 'America/Anchorage',
      );
      // AKST is UTC-9 in December.
      expect(start, DateTime.utc(2026, 12, 5, 9));
      expect(start.isUtc, isTrue);
    });

    test('positive-offset zones start their day on the previous UTC date',
        () {
      final start = startOfLocalDayUtc(
        year: 2026,
        month: 12,
        day: 21,
        zone: 'Pacific/Guam',
      );
      // Guam is UTC+10, so local midnight is 14:00 UTC the day before.
      expect(start, DateTime.utc(2026, 12, 20, 14));
    });

    test('survives a spring-forward day with no local midnight', () {
      // Nothing in the US skips midnight itself, but the helper must not
      // throw on a zone transition day regardless.
      final start = startOfLocalDayUtc(
        year: 2026,
        month: 3,
        day: 8,
        zone: 'America/Denver',
      );
      expect(start.isUtc, isTrue);
    });

    test('local day lengths vary across DST transitions', () {
      final springStart = startOfLocalDayUtc(
          year: 2026, month: 3, day: 8, zone: 'America/Denver');
      final springEnd = startOfLocalDayUtc(
          year: 2026, month: 3, day: 9, zone: 'America/Denver');
      expect(springEnd.difference(springStart), const Duration(hours: 23));

      // Phoenix does not observe DST, so its days stay 24 hours long.
      final phoenixStart = startOfLocalDayUtc(
          year: 2026, month: 3, day: 8, zone: 'America/Phoenix');
      final phoenixEnd = startOfLocalDayUtc(
          year: 2026, month: 3, day: 9, zone: 'America/Phoenix');
      expect(phoenixEnd.difference(phoenixStart), const Duration(hours: 24));
    });

    test('localDateOf reports the location calendar date', () {
      // 2026-12-05T06:00Z is still 2026-12-04 in Alaska.
      final instant = DateTime.utc(2026, 12, 5, 6);
      expect(localDateOf(instant, 'America/Anchorage'),
          DateTime.utc(2026, 12, 4));
      expect(localDateOf(instant, 'UTC'), DateTime.utc(2026, 12, 5));
      // ...and already 2026-12-05 on Guam.
      expect(localDateOf(instant, 'Pacific/Guam'), DateTime.utc(2026, 12, 5));
    });

    test('toZone falls back to UTC for an unknown zone', () {
      final instant = DateTime.utc(2026, 12, 5, 6);
      expect(toZone(instant, 'Nowhere/Nothing'), instant);
    });
  });
}
