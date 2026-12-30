/// Moon calculations, checked against Swiss Ephemeris.
///
/// Reference values are in `fixtures/astronomy_reference.json`: every
/// moonrise and moonset of 2026 in five places, every principal phase, and
/// positions through the year. They come from Swiss Ephemeris 2.10.03
/// (https://www.astro.com/swisseph/) through pyswisseph 2.10.3.2, using the
/// US Naval Observatory's rise and set convention. Regenerate them with
/// `tool/astronomy_reference.py`.
///
/// Everything runs offline. The clock is fixed and any HTTP request fails.
library;

import 'package:http/testing.dart';
import 'package:sky_report/sky_report.dart';
import 'package:test/test.dart';

import 'support/astronomy_reference.dart';

/// A [Sky] whose clock reads [now] and which fails the test if it reaches
/// for the network.
Sky offlineSky([DateTime? now]) => Sky(
      userAgent: 'sky_report-test/1.0 (test@example.gov)',
      httpClient: MockClient((request) => fail('network: ${request.url}')),
      clock: () => now ?? DateTime.utc(2026, 7, 1, 12),
    );

void main() {
  final reference = AstronomyReference.load();
  final anchorage = reference.place('anchorage');
  final utqiagvik = reference.place('utqiagvik');
  final guam = reference.place('guam');

  MoonDay moonOn(ReferencePlace place, int month, int day, {DateTime? now}) =>
      offlineSky(now).moonFor(place.location, DateTime.utc(2026, month, day));

  group('moonrise and moonset against Swiss Ephemeris', () {
    for (final place in reference.places) {
      test('${place.name}, every local day of 2026', () {
        final sky = offlineSky();
        for (var i = 0; i < 365; i++) {
          final date = DateTime.utc(2026, 1, 1 + i);
          final moon = sky.moonFor(place.location, date);
          final events = place.on(date, place.moon);
          final rise = events.where((e) => e.isRising).firstOrNull;
          final set = events.where((e) => !e.isRising).firstOrNull;

          final reason = '${place.name} $date';
          // The brief allows five minutes. The model does far better, so
          // hold it to 30 seconds and catch a regression early.
          expect(moon.moonrise, closeToTime(rise?.time, 30), reason: reason);
          expect(moon.moonset, closeToTime(set?.time, 30), reason: reason);
          expect(
            moon.kind,
            switch ((rise, set)) {
              (null, null) =>
                anyOf(MoonDayKind.neverRises, MoonDayKind.neverSets),
              (_, null) => MoonDayKind.onlyRise,
              (null, _) => MoonDayKind.onlySet,
              _ => MoonDayKind.normal,
            },
            reason: reason,
          );
        }
      });

      test('${place.name}, the next event when a day has none', () {
        final sky = offlineSky();
        // Stop in November so that every "next" is inside the reference.
        for (var i = 0; i < 320; i++) {
          final date = DateTime.utc(2026, 1, 1 + i);
          final moon = sky.moonFor(place.location, date);
          final end = place.endOf(date);
          DateTime? next(bool rising) => place.moon
              .firstWhere((e) => e.isRising == rising && !e.time.isBefore(end))
              .time;

          expect(
            moon.nextMoonrise,
            closeToTime(moon.moonrise == null ? next(true) : null, 30),
            reason: '${place.name} $date',
          );
          expect(
            moon.nextMoonset,
            closeToTime(moon.moonset == null ? next(false) : null, 30),
            reason: '${place.name} $date',
          );
        }
      });
    }
  });

  group('phase against Swiss Ephemeris', () {
    test('every principal phase of 2026, to within three minutes', () {
      final phases = reference.phases
          .where((p) => localDateOf(p.time, kAlaskaZone).year == 2026)
          .toList();
      expect(phases.length, greaterThanOrEqualTo(49));

      final sky = offlineSky();
      for (final expected in phases) {
        final date = localDateOf(expected.time, kAlaskaZone);
        final moon = sky.moonFor(anchorage.location, date);
        expect(moon.phase.name, expected.name, reason: '$date');
        expect(moon.phase.isPrincipal, isTrue);
        expect(moon.principalPhaseAt, closeToTime(expected.time, 180));
      }
    });

    test('names run in order and a principal phase lasts one day', () {
      final sky = offlineSky();
      final days = <MoonDay>[
        for (var i = 0; i < 365; i++)
          sky.moonFor(anchorage.location, DateTime.utc(2026, 1, 1 + i)),
      ];
      for (var i = 1; i < days.length; i++) {
        final before = days[i - 1].phase;
        final after = days[i].phase;
        final step = (after.index - before.index) % 8;
        expect(step, before.isPrincipal ? 1 : lessThanOrEqualTo(1),
            reason: '${days[i].date}');
        expect(days[i].principalPhaseAt == null, !after.isPrincipal);
      }
    });

    test('phase and illuminated fraction through the year', () {
      for (final sample in reference.samples) {
        expect(
          LunarPosition.phaseFractionAt(sample.at),
          closeTo(sample.phaseFraction, 0.0002),
        );
        expect(
          LunarPosition.illuminatedFractionAt(sample.at),
          closeTo(sample.illuminated, 0.0005),
        );
      }
    });

    test('waxing before full and waning after', () {
      // Full moon 2026-06-29 23:57 UTC.
      final waxing = moonOn(anchorage, 6, 25);
      expect(waxing.phase, MoonPhase.waxingGibbous);
      expect(waxing.isWaxing, isTrue);
      expect(waxing.isWaning, isFalse);

      final waning = moonOn(anchorage, 7, 3);
      expect(waning.phase, MoonPhase.waningGibbous);
      expect(waning.isWaxing, isFalse);
      expect(waning.isWaning, isTrue);
    });

    test('a phase belongs to the local date, not the UTC date', () {
      // Full at 2026-02-01 22:09 UTC: already 2 February in Guam.
      expect(moonOn(anchorage, 2, 1).phase, MoonPhase.fullMoon);
      expect(moonOn(guam, 2, 1).phase, MoonPhase.waxingGibbous);
      expect(moonOn(guam, 2, 2).phase, MoonPhase.fullMoon);
    });
  });

  group('instant', () {
    test('is now for today at the location', () {
      final now = DateTime.utc(2026, 7, 2, 3, 30); // still 1 July in Alaska
      final moon = offlineSky(now).moonFor(anchorage.location);
      expect(moon.date, DateTime.utc(2026, 7, 1));
      expect(moon.instant, now);
      expect(moon.phaseFraction, LunarPosition.phaseFractionAt(now));
    });

    test('is local noon for any other date', () {
      expect(moonOn(anchorage, 1, 15).instant, DateTime.utc(2026, 1, 15, 21));
      expect(moonOn(anchorage, 8, 15).instant, DateTime.utc(2026, 8, 15, 20));
      expect(moonOn(guam, 1, 15).instant, DateTime.utc(2026, 1, 15, 2));
    });
  });

  group('position against Swiss Ephemeris', () {
    for (final place in reference.places) {
      test('${place.name}, moon and sun through the year', () {
        final sky = offlineSky();
        for (final sample in reference.samples) {
          final expected = sample.places[place.name]!;
          expect(
            sky.moonPositionAt(place.location, sample.at),
            closeToPosition(expected.moon, 0.02),
            reason: 'moon ${sample.at}',
          );
          expect(
            sky.sunPositionAt(place.location, sample.at),
            closeToPosition(expected.sun, 0.02),
            reason: 'sun ${sample.at}',
          );
        }
      });
    }

    test('the moon is low and in the east when it rises', () {
      final rise = moonOn(anchorage, 9, 26).moonrise!;
      final position = offlineSky().moonPositionAt(anchorage.location, rise);
      // The upper limb is on the horizon, so the centre is just below it.
      expect(position.altitude, closeTo(-0.83, 0.03));
      expect(position.azimuth, inInclusiveRange(45, 135));
    });

    test('positions default to now', () {
      final now = DateTime.utc(2026, 3, 4, 5, 6);
      final sky = offlineSky(now);
      expect(sky.moonPositionAt(anchorage.location),
          sky.moonPositionAt(anchorage.location, now));
      expect(sky.sunPositionAt(anchorage.location),
          sky.sunPositionAt(anchorage.location, now));
    });
  });

  group('Utqiaġvik', () {
    test('has days when the moon never rises and days it never sets', () {
      final kinds = <MoonDayKind>{};
      for (var i = 0; i < 365; i++) {
        final date = DateTime.utc(2026, 1, 1 + i);
        final moon = offlineSky().moonFor(utqiagvik.location, date);
        kinds.add(moon.kind);
        if (!moon.kind.isContinuous) continue;

        expect(moon.moonrise, isNull);
        expect(moon.moonset, isNull);
        expect(moon.nextMoonrise, isNotNull);
        expect(moon.nextMoonset, isNotNull);
        // Up all day must set first; down all day must rise first.
        expect(
          moon.nextMoonset!.isBefore(moon.nextMoonrise!),
          moon.kind == MoonDayKind.neverSets,
          reason: '$date',
        );
        // And the position has to agree at every hour.
        final up = moon.kind == MoonDayKind.neverSets;
        final start = startOf(utqiagvik, date);
        for (var hour = 0; hour < 24; hour++) {
          final altitude = offlineSky()
              .moonPositionAt(
                  utqiagvik.location, start.add(Duration(hours: hour)))
              .altitude;
          expect(altitude, up ? greaterThan(-0.9) : lessThan(-0.7));
        }
      }
      expect(kinds, MoonDayKind.values.toSet());
    });

    test('polar night: the full moon stays up while the sun stays down', () {
      final sky = offlineSky();
      final date = DateTime.utc(2026, 12, 23);
      expect(sky.sunFor(utqiagvik.location, date).kind, SunDayKind.polarNight);
      final moon = sky.moonFor(utqiagvik.location, date);
      expect(moon.phase, MoonPhase.fullMoon);
      expect(moon.kind, MoonDayKind.neverSets);
    });

    test('midnight sun: the full moon stays down while the sun stays up', () {
      final sky = offlineSky();
      final date = DateTime.utc(2026, 6, 29);
      expect(sky.sunFor(utqiagvik.location, date).kind, SunDayKind.midnightSun);
      final moon = sky.moonFor(utqiagvik.location, date);
      expect(moon.phase, MoonPhase.fullMoon);
      expect(moon.kind, MoonDayKind.neverRises);
    });

    test('a day with two moonrises reports the first', () {
      // Swiss Ephemeris: rise 00:35, set 16:41, rise 23:56 local.
      final date = DateTime.utc(2026, 7, 7);
      final events = utqiagvik.on(date, utqiagvik.moon);
      expect(events.map((e) => e.isRising), <bool>[true, false, true]);
      final moon = offlineSky().moonFor(utqiagvik.location, date);
      expect(moon.kind, MoonDayKind.normal);
      expect(moon.moonrise, closeToTime(events.first.time, 30));
    });
  });

  group('local day edges', () {
    test('the 23-hour and 25-hour days cover exactly their own events', () {
      for (final (month, day, hours) in <(int, int, int)>[
        (3, 8, 23),
        (11, 1, 25),
      ]) {
        for (final place in <ReferencePlace>[anchorage, utqiagvik]) {
          final date = DateTime.utc(2026, month, day);
          final start = startOf(place, date);
          final end = place.endOf(date);
          expect(end.difference(start), Duration(hours: hours));

          final moon = moonOn(place, month, day);
          for (final event in <DateTime?>[moon.moonrise, moon.moonset]) {
            if (event == null) continue;
            expect(event.isBefore(start), isFalse);
            expect(event.isBefore(end), isTrue);
          }
          expect(moon.instant.difference(start).inHours, hours - 12);
        }
      }
    });

    test('a moonset after local midnight belongs to the next day', () {
      // The 2026-09-26 full moon rises in the evening in Anchorage and sets
      // the following morning.
      final evening = moonOn(anchorage, 9, 26);
      final morning = moonOn(anchorage, 9, 27);
      expect(evening.moonset!.isBefore(evening.moonrise!), isTrue);
      expect(morning.moonset!.isAfter(evening.moonrise!), isTrue);
      expect(
        morning.moonset!.difference(evening.moonrise!),
        lessThan(const Duration(hours: 16)),
      );
      expect(localDateOf(morning.moonset!, kAlaskaZone).day, 27);
    });

    test('Guam events stay on the Guam date, a day ahead of UTC', () {
      for (var day = 1; day <= 30; day++) {
        final moon = moonOn(guam, 6, day);
        for (final event in <DateTime?>[moon.moonrise, moon.moonset]) {
          if (event == null) continue;
          expect(event.isUtc, isTrue);
          expect(localDateOf(event, 'Pacific/Guam'), moon.date);
        }
      }
    });

    test('the poles do not break the search', () {
      for (final lat in <double>[90, -90]) {
        final moon = offlineSky().moonFor(
          SkyLocation(lat: lat, lon: 0, timeZone: 'UTC'),
          DateTime.utc(2026, 5, 1),
        );
        expect(moon.nextMoonrise ?? moon.moonrise, isNotNull);
        expect(moon.nextMoonset ?? moon.moonset, isNotNull);
      }
    });
  });

  group('JSON and equality', () {
    test('round-trips every field', () {
      for (final moon in <MoonDay>[
        moonOn(anchorage, 2, 1),
        moonOn(utqiagvik, 12, 23),
        moonOn(utqiagvik, 6, 29),
      ]) {
        final copy = MoonDay.fromJson(moon.toJson());
        expect(copy, moon);
        expect(copy.hashCode, moon.hashCode);
      }
      expect(moonOn(anchorage, 2, 1), isNot(moonOn(anchorage, 2, 2)));
    });
  });
}

/// The UTC instant [date] starts at [place].
DateTime startOf(ReferencePlace place, DateTime date) => startOfLocalDayUtc(
      year: date.year,
      month: date.month,
      day: date.day,
      zone: place.zone,
    );
