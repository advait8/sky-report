/// Sun calculations, checked against published almanac values and against
/// Swiss Ephemeris (see `moon_test.dart` for the source of the reference).
///
/// These run offline and synchronously; no fixture or HTTP is involved.
library;

import 'package:sky_report/sky_report.dart';
import 'package:sky_report/src/sun/sun_calculator.dart' show kArcPairingHorizon;
import 'package:test/test.dart';

import 'support/astronomy_reference.dart';

/// Builds a calculator for a location in its own resolved zone.
SunCalculator calculatorFor(double lat, double lon) {
  final location = SkyLocation(lat: lat, lon: lon);
  return SunCalculator(
    location: location,
    zone: resolveTimeZone(lat: lat, lon: lon),
  );
}

/// Local wall-clock `HH:MM` for a UTC instant at a location.
String localHhmm(DateTime utc, double lat, double lon) {
  final local = toZone(utc, resolveTimeZone(lat: lat, lon: lon));
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

/// Matches a [Duration] within [tolerance].
Matcher closeToDuration(Duration expected, Duration tolerance) =>
    predicate<Duration>(
      (Duration actual) => (actual - expected).abs() <= tolerance,
      'within $tolerance of $expected',
    );

void main() {
  // Coordinates used throughout, matching the recorded fixtures.
  const utqiagvik = (71.29, -156.79);
  const fairbanks = (64.84, -147.72);
  const adak = (51.88, -176.65);
  const guam = (13.44, 144.79);
  const pagoPago = (-14.28, -170.70);
  const honolulu = (21.31, -157.86);
  const newYork = (40.71, -74.01);

  group('polar night', () {
    test('Utqiaġvik on 2026-12-04 is polar night', () {
      final sun = calculatorFor(utqiagvik.$1, utqiagvik.$2)
          .forDate(DateTime.utc(2026, 12, 4));

      expect(sun.kind, SunDayKind.polarNight);
      expect(sun.isPolarNight, isTrue);
      expect(sun.sunrise, isNull);
      expect(sun.sunset, isNull);
      expect(sun.dayLength, Duration.zero);
    });

    test('next sunrise after the 2026 polar night is in late January 2027', () {
      final sun = calculatorFor(utqiagvik.$1, utqiagvik.$2)
          .forDate(DateTime.utc(2026, 12, 4));

      final next = sun.nextSunrise;
      expect(next, isNotNull, reason: 'polar night must report a return');
      expect(next!.year, 2027);
      expect(next.month, 1);
      // Published almanacs put the sun's return at Utqiaġvik on 22–23 Jan.
      expect(next.day, inInclusiveRange(21, 25));
      expect(sun.nextSunset, isNull);
    });

    test('solar noon is still defined during the polar night', () {
      // The sun does not rise, but it still crosses the meridian, and the
      // UI needs a reference point for "the brightest part of the day".
      final sun = calculatorFor(utqiagvik.$1, utqiagvik.$2)
          .forDate(DateTime.utc(2026, 12, 4));
      expect(sun.solarNoon, isNotNull);
      expect(localHhmm(sun.solarNoon!, utqiagvik.$1, utqiagvik.$2), '13:17');
    });

    test('civil twilight still occurs during the polar night', () {
      final sun = calculatorFor(utqiagvik.$1, utqiagvik.$2)
          .forDate(DateTime.utc(2026, 12, 4));
      expect(sun.civilDawn, isNotNull);
      expect(sun.civilDusk, isNotNull);
      expect(sun.civilDawn!.isBefore(sun.civilDusk!), isTrue);
    });
  });

  group('midnight sun', () {
    test('Utqiaġvik on 2026-06-21 is midnight sun', () {
      final sun = calculatorFor(utqiagvik.$1, utqiagvik.$2)
          .forDate(DateTime.utc(2026, 6, 21));

      expect(sun.kind, SunDayKind.midnightSun);
      expect(sun.isMidnightSun, isTrue);
      expect(sun.sunrise, isNull);
      expect(sun.sunset, isNull);
      expect(sun.dayLength, const Duration(hours: 24));
    });

    test('next sunset is in late July or early August', () {
      final sun = calculatorFor(utqiagvik.$1, utqiagvik.$2)
          .forDate(DateTime.utc(2026, 6, 21));

      final next = sun.nextSunset;
      expect(next, isNotNull);
      expect(next!.year, 2026);
      expect(next.month, anyOf(7, 8));
      if (next.month == 7) expect(next.day, greaterThanOrEqualTo(25));
      if (next.month == 8) expect(next.day, lessThanOrEqualTo(5));
      expect(sun.nextSunrise, isNull);
    });

    test('kind comes from the DayType enum, not its boolean flags', () {
      // `daylight` gives allDay and allNight identical isNoChange,
      // hasSunrise and hasSunset values, so a flag-based mapping would
      // collapse these two days into one kind. They must differ.
      final calculator = calculatorFor(utqiagvik.$1, utqiagvik.$2);
      final summer = calculator.forDate(DateTime.utc(2026, 6, 21));
      final winter = calculator.forDate(DateTime.utc(2026, 12, 4));

      expect(summer.sunrise, isNull);
      expect(summer.sunset, isNull);
      expect(winter.sunrise, isNull);
      expect(winter.sunset, isNull);
      expect(summer.kind, isNot(winter.kind));
      expect(summer.kind, SunDayKind.midnightSun);
      expect(winter.kind, SunDayKind.polarNight);
    });
  });

  group('transition days', () {
    test('2026-01-22 at Utqiaġvik is the first day the sun returns', () {
      final calculator = calculatorFor(utqiagvik.$1, utqiagvik.$2);
      final before = calculator.forDate(DateTime.utc(2026, 1, 21));
      final transition = calculator.forDate(DateTime.utc(2026, 1, 22));

      expect(before.kind, SunDayKind.polarNight);
      expect(transition.kind, SunDayKind.normal);
      expect(transition.sunrise, isNotNull);
      expect(transition.sunset, isNotNull);
      // Swiss Ephemeris: rise 13:23:41, set 13:54:59.
      expect(
        transition.dayLength,
        closeToDuration(
          const Duration(minutes: 31, seconds: 18),
          const Duration(minutes: 2),
        ),
      );
      // A sliver of a day: minutes, not hours.
      expect(transition.dayLength, lessThan(const Duration(hours: 1)));
      expect(transition.dayLength, greaterThan(Duration.zero));
      // The sun cannot set without having risen first.
      expect(transition.sunset!.isAfter(transition.sunrise!), isTrue);
    });

    test('2026-05-10 at Utqiaġvik rises without setting', () {
      final sun = calculatorFor(utqiagvik.$1, utqiagvik.$2)
          .forDate(DateTime.utc(2026, 5, 10));

      expect(sun.kind, SunDayKind.riseOnly);
      expect(sun.sunrise, isNotNull);
      expect(sun.sunset, isNull);
    });
  });

  group('day length against almanac values', () {
    test('Fairbanks on the December solstice is about 3 h 41 min', () {
      final sun = calculatorFor(fairbanks.$1, fairbanks.$2)
          .forDate(DateTime.utc(2026, 12, 21));

      expect(sun.kind, SunDayKind.normal);
      expect(
        sun.dayLength,
        closeToDuration(
          const Duration(hours: 3, minutes: 41),
          const Duration(minutes: 5),
        ),
      );
      // Published almanac: sunrise 10:58, sunset 14:40 AKST.
      expect(localHhmm(sun.sunrise!, fairbanks.$1, fairbanks.$2), '10:58');
      expect(localHhmm(sun.sunset!, fairbanks.$1, fairbanks.$2), '14:39');
    });

    test('Fairbanks on the June solstice is about 21 h 50 min', () {
      // The regression this protects: the sun sets at 00:48 and rises
      // again at 02:56 on the same calendar day. Pairing the sunrise with
      // the sunset that merely *falls inside* the same local day gives a
      // negative span, and reports the longest day of the year as zero.
      final sun = calculatorFor(fairbanks.$1, fairbanks.$2)
          .forDate(DateTime.utc(2026, 6, 21));

      expect(sun.kind, SunDayKind.normal);
      expect(
        sun.dayLength,
        closeToDuration(
          const Duration(hours: 21, minutes: 49),
          const Duration(minutes: 5),
        ),
      );
      expect(sun.sunset!.isAfter(sun.sunrise!), isTrue);
    });

    test('day length change at Fairbanks near the March equinox', () {
      final sun = calculatorFor(fairbanks.$1, fairbanks.$2)
          .forDate(DateTime.utc(2026, 3, 20));

      // Fairbanks gains roughly six and a half minutes a day in March.
      expect(sun.dayLengthChange.inSeconds, greaterThan(6 * 60));
      expect(sun.dayLengthChange.inSeconds, lessThan(7 * 60));
    });

    test('day length change is negative after the autumn equinox', () {
      final sun = calculatorFor(fairbanks.$1, fairbanks.$2)
          .forDate(DateTime.utc(2026, 9, 22));

      expect(sun.dayLengthChange.isNegative, isTrue);
      expect(sun.dayLengthChange.inSeconds.abs(), greaterThan(6 * 60));
    });

    test('equatorial locations barely change day to day', () {
      final sun = calculatorFor(honolulu.$1, honolulu.$2)
          .forDate(DateTime.utc(2026, 12, 21));

      expect(sun.dayLengthChange.inSeconds.abs(), lessThan(60));
    });
  });

  group('local calendar day anchoring', () {
    test('Adak is computed in America/Adak, not America/Anchorage', () {
      // Adak keeps Hawaii–Aleutian time. NWS reports America/Anchorage
      // for this point, which would shift every time by an hour.
      expect(
        resolveTimeZone(lat: adak.$1, lon: adak.$2),
        'America/Adak',
      );

      final sun =
          calculatorFor(adak.$1, adak.$2).forDate(DateTime.utc(2026, 12, 4));
      expect(sun.kind, SunDayKind.normal);
      expect(localHhmm(sun.sunrise!, adak.$1, adak.$2), '09:36');
      expect(localHhmm(sun.sunset!, adak.$1, adak.$2), '17:37');
    });

    test('Guam keeps sunrise and sunset on the same local day', () {
      // Guam is UTC+10, so its sunset falls on the following UTC date.
      // `daylight` pins events to the UTC date of the input, which would
      // place the sunset a day away from the sunrise.
      final sun =
          calculatorFor(guam.$1, guam.$2).forDate(DateTime.utc(2026, 12, 21));

      expect(sun.kind, SunDayKind.normal);
      expect(sun.sunset!.isAfter(sun.sunrise!), isTrue);
      expect(
          sun.dayLength,
          closeToDuration(
            const Duration(hours: 11, minutes: 20),
            const Duration(minutes: 5),
          ));

      final rise = toZone(sun.sunrise!, 'Pacific/Guam');
      final set = toZone(sun.sunset!, 'Pacific/Guam');
      expect(rise.day, 21);
      expect(set.day, 21, reason: 'both events belong to the same local day');
    });

    test('southern hemisphere seasons are inverted', () {
      final calculator = calculatorFor(pagoPago.$1, pagoPago.$2);
      final december = calculator.forDate(DateTime.utc(2026, 12, 21));
      final june = calculator.forDate(DateTime.utc(2026, 6, 21));

      // December is summer south of the equator.
      expect(december.dayLength, greaterThan(june.dayLength));
    });

    test('every returned DateTime is UTC', () {
      final sun = calculatorFor(newYork.$1, newYork.$2)
          .forDate(DateTime.utc(2026, 6, 21));

      for (final value in <DateTime?>[
        sun.sunrise,
        sun.sunset,
        sun.civilDawn,
        sun.civilDusk,
        sun.solarNoon,
      ]) {
        expect(value, isNotNull);
        expect(value!.isUtc, isTrue);
      }
    });

    test('civil twilight brackets sunrise and sunset', () {
      final sun = calculatorFor(newYork.$1, newYork.$2)
          .forDate(DateTime.utc(2026, 12, 21));

      expect(sun.civilDawn!.isBefore(sun.sunrise!), isTrue);
      expect(sun.civilDusk!.isAfter(sun.sunset!), isTrue);
    });

    test('solar noon falls between sunrise and sunset', () {
      for (final town in <(double, double)>[
        fairbanks,
        newYork,
        guam,
        pagoPago,
        honolulu,
      ]) {
        final sun =
            calculatorFor(town.$1, town.$2).forDate(DateTime.utc(2026, 12, 21));
        expect(sun.solarNoon!.isAfter(sun.sunrise!), isTrue,
            reason: 'at ${town.$1},${town.$2}');
        expect(sun.solarNoon!.isBefore(sun.sunset!), isTrue,
            reason: 'at ${town.$1},${town.$2}');
      }
    });
  });

  group('sunrise and sunset against Swiss Ephemeris', () {
    for (final place in AstronomyReference.load().places) {
      test('${place.name}, every local day of 2026', () {
        final calculator = SunCalculator(
          location: place.location,
          zone: place.zone,
        );
        for (var i = 0; i < 365; i++) {
          final date = DateTime.utc(2026, 1, 1 + i);
          final sun = calculator.forDate(date);
          final events = place.on(date, place.sun);
          final rise = events.where((e) => e.isRising).firstOrNull;
          // A sunset closes the arc its sunrise opened, up to 48 h later.
          final set = rise == null
              ? events.firstOrNull
              : place.sun
                  .where((e) =>
                      !e.isRising &&
                      e.time.isAfter(rise.time) &&
                      e.time.difference(rise.time) < kArcPairingHorizon)
                  .firstOrNull;

          // Where the sun skims along the horizon, a hundredth of a degree
          // is most of a minute.
          expect(sun.sunrise, closeToTime(rise?.time, 60), reason: '$date');
          expect(sun.sunset, closeToTime(set?.time, 60), reason: '$date');
        }
      });
    }
  });

  group('SolarPosition', () {
    test('altitude is highest at solar noon', () {
      const position = SolarPosition(latitude: 40.71, longitude: -74.01);
      final noon = position.solarNoonOn(DateTime.utc(2026, 6, 21));

      final atNoon = position.altitudeAt(noon);
      for (final offset in <int>[-180, -60, -5, 5, 60, 180]) {
        expect(
          position.altitudeAt(noon.add(Duration(minutes: offset))),
          lessThan(atNoon),
        );
      }
    });

    test('finds exactly one rise and one set on an ordinary day', () {
      const position = SolarPosition(latitude: 40.71, longitude: -74.01);
      final crossings = position.crossings(
        from: DateTime.utc(2026, 6, 21, 4),
        to: DateTime.utc(2026, 6, 22, 4),
      );

      expect(crossings.where((SunCrossing c) => c.isRising).length, 1);
      expect(crossings.where((SunCrossing c) => !c.isRising).length, 1);
    });

    test('finds no crossings inside the polar night', () {
      const position = SolarPosition(latitude: 71.29, longitude: -156.79);
      final crossings = position.crossings(
        from: DateTime.utc(2026, 12, 4, 9),
        to: DateTime.utc(2026, 12, 5, 9),
      );

      expect(crossings, isEmpty);
    });
  });
}
