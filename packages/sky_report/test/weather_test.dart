/// Weather parsing and conversion, against recorded NWS payloads.
library;

import 'package:sky_report/sky_report.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('observations', () {
    test('parses a complete observation and converts units', () {
      // Denver / Broomfield (KBJC), recorded 2026-12-04T23:50Z.
      final observation = parseObservation(fixtureJson('denver_obs0_KBJC'))!;

      expect(observation.stationId, 'KBJC');
      expect(observation.stationName, 'Broomfield / Jeffco');
      expect(observation.observedAt, DateTime.utc(2026, 12, 4, 23, 50));
      expect(observation.observedAt.isUtc, isTrue);

      // NWS serves degC; 6 °C is 42.8 °F.
      expect(observation.temperatureC, 6);
      expect(observation.temperatureF, closeTo(42.8, 0.01));

      // Wind chill stands in for "feels like" when NWS supplies it.
      expect(observation.feelsLikeC, closeTo(3.6378, 0.001));
      expect(observation.feelsLikeF, closeTo(38.548, 0.01));

      // NWS serves km/h; 11.16 km/h is 6.93 mph.
      expect(observation.windSpeedKmh, closeTo(11.16, 0.001));
      expect(observation.windSpeedMph, closeTo(6.934, 0.01));

      expect(observation.windDirectionDegrees, 320);
      expect(observation.windDirectionCompass, 'NW');
      expect(observation.relativeHumidity, closeTo(81.08, 0.01));
      expect(observation.shortDescription, 'Clear');
      expect(observation.iconUrl, contains('api.weather.gov/icons'));
      expect(observation.hasTemperature, isTrue);
    });

    test('raw SI values are kept alongside the converted ones', () {
      final observation = parseObservation(fixtureJson('fairbanks_obs0_PAFA'))!;

      expect(observation.temperatureC, -14);
      expect(observation.temperatureF, closeTo(6.8, 0.01));
      expect(observation.temperatureC, isNot(observation.temperatureF));
    });

    test('a null gust does not become zero', () {
      // "value": null must survive as null; a missing gust is not calm.
      final observation = parseObservation(fixtureJson('denver_obs0_KBJC'))!;
      expect(observation.windGustMph, isNull);
    });

    test('a null-temperature observation parses without throwing', () {
      // Honolulu's nearest station reports a null temperature.
      final observation = parseObservation(fixtureJson('honolulu_obs0_PHNL'))!;

      expect(observation.temperatureC, isNull);
      expect(observation.temperatureF, isNull);
      expect(observation.hasTemperature, isFalse);
      // The rest of the payload still parses.
      expect(observation.stationId, 'PHNL');
      expect(observation.observedAt, isNotNull);
    });

    test('falls back to the next station when the first has no temperature',
        () {
      final fake = FakeNws('honolulu');
      final client = NwsClient(
        userAgent: 'test/1.0 (test@example.gov)',
        httpClient: fake.client,
        clock: TestClock(recordedAt).call,
        retryDelay: Duration.zero,
      );

      return client.latestObservation(<String>['PHNL', 'PHNG']).then((result) {
        // PHNL has a null temperature, so PHNG (23.3 °C) is used instead.
        expect(result.value, isNotNull);
        expect(result.value!.stationId, 'PHNG');
        expect(result.value!.temperatureC, closeTo(23.3, 0.01));
        expect(result.value!.temperatureF, closeTo(73.94, 0.01));
        expect(fake.countFor('/stations/PHNL/'), 1);
        expect(fake.countFor('/stations/PHNG/'), 1);
      });
    });

    test('tries at most three stations', () async {
      final fake = FakeNws('guam');
      final client = NwsClient(
        userAgent: 'test/1.0 (test@example.gov)',
        httpClient: fake.client,
        clock: TestClock(recordedAt).call,
        retryDelay: Duration.zero,
      );

      // Both recorded Guam stations report null temperatures.
      final result = await client.latestObservation(
        <String>['PGUM', 'PGUA', 'PGWT', 'PGRO'],
      );

      expect(result.value, isNull);
      expect(fake.countFor('/observations/latest'), 3);
    });

    test('skips an observation older than two hours', () async {
      final fake = FakeNws('sanjuan');
      final client = NwsClient(
        userAgent: 'test/1.0 (test@example.gov)',
        httpClient: fake.client,
        clock: TestClock(recordedAt).call,
        retryDelay: Duration.zero,
      );

      // TJPS was recorded a day earlier than TJSJ, so asking for it first
      // must still produce the fresher reading.
      final result = await client.latestObservation(<String>['TJPS', 'TJSJ']);

      expect(result.value!.stationId, 'TJSJ');
      expect(
          result.value!.ageAt(recordedAt), lessThan(const Duration(hours: 2)));
    });
  });

  group('forecasts', () {
    test('parses the seven-day forecast', () {
      final periods = parseForecastPeriods(fixtureJson('denver_forecast'));

      expect(periods, isNotEmpty);
      final first = periods.first;
      expect(first.number, 1);
      expect(first.name, 'This Afternoon');
      expect(first.isDaytime, isTrue);
      expect(first.temperature, 50);
      expect(first.temperatureUnit, 'F');
      expect(first.shortForecast, 'Partly Sunny');
      expect(first.detailedForecast, isNotNull);
      expect(first.probabilityOfPrecipitation, 2);
      expect(first.windSpeed, '5 mph');
      expect(first.windDirection, 'ESE');
      expect(first.startTime.isUtc, isTrue);
      expect(first.endTime.isAfter(first.startTime), isTrue);
    });

    test('forecast periods alternate day and night', () {
      final periods = parseForecastPeriods(fixtureJson('chicago_forecast'));
      for (var i = 1; i < periods.length; i++) {
        expect(periods[i].isDaytime, isNot(periods[i - 1].isDaytime),
            reason: 'period $i should alternate');
      }
    });

    test('parses the hourly forecast', () {
      final periods =
          parseForecastPeriods(fixtureJson('denver_forecast_hourly'));

      expect(periods.length, greaterThanOrEqualTo(24));
      expect(periods.first.duration, const Duration(hours: 1));
      // Hourly periods carry no prose summary.
      expect(periods.first.detailedForecast, isNull);
    });

    test('periods with no start or end time are skipped, not fatal', () {
      final body = <String, dynamic>{
        'properties': <String, dynamic>{
          'periods': <dynamic>[
            <String, dynamic>{'number': 1, 'startTime': null},
            <String, dynamic>{
              'number': 2,
              'startTime': '2026-12-05T00:00:00+00:00',
              'endTime': '2026-12-05T01:00:00+00:00',
              'temperature': 30,
            },
          ],
        },
      };

      final periods = parseForecastPeriods(body);
      expect(periods, hasLength(1));
      expect(periods.single.number, 2);
    });

    test('a structurally broken payload raises ParseError', () {
      expect(
        () => parseForecastPeriods(<String, dynamic>{'nope': true}),
        throwsA(isA<ParseError>()),
      );
    });
  });

  group('alerts', () {
    test('keeps non-winter event types', () {
      // Miami's active alert is a Rip Current Statement. A winter-only
      // filter would drop it and report "no alerts" during a hazard.
      final alerts = parseAlerts(fixtureJson('miami_alerts'));

      expect(alerts, hasLength(1));
      expect(alerts.single.event, 'Rip Current Statement');
      expect(alerts.single.severity, AlertSeverity.moderate);
      expect(alerts.single.urgency, AlertUrgency.expected);
      expect(alerts.single.certainty, AlertCertainty.likely);
      expect(alerts.single.senderName, 'NWS Miami FL');
      expect(alerts.single.areaDescription, contains('Broward'));
      expect(alerts.single.instruction, isNotNull);
      expect(alerts.single.onset, isNotNull);
      expect(alerts.single.onset!.isUtc, isTrue);
    });

    test('sorts by severity, then onset', () {
      final alerts = parseAlerts(fixtureJson('mixed_alerts'));

      expect(alerts.length, greaterThanOrEqualTo(5));

      // Severity is non-decreasing down the list.
      for (var i = 1; i < alerts.length; i++) {
        expect(
          alerts[i].severity.index,
          greaterThanOrEqualTo(alerts[i - 1].severity.index),
          reason: 'alert $i out of severity order',
        );
      }

      // Within one severity, onset is non-decreasing.
      for (var i = 1; i < alerts.length; i++) {
        if (alerts[i].severity != alerts[i - 1].severity) continue;
        final previous = alerts[i - 1].onset;
        final current = alerts[i].onset;
        if (previous == null || current == null) continue;
        expect(current.isBefore(previous), isFalse,
            reason: 'alert $i out of onset order within severity');
      }

      expect(alerts.first.severity, AlertSeverity.extreme);
      expect(alerts.first.event, 'Blizzard Warning');
    });

    test('a missing onset falls back to the effective time', () {
      // The recorded "Test Message" has "onset": null but a real
      // "effective" timestamp. Leaving onset null there would push it to
      // the bottom of its severity band for no good reason. It has status
      // Test, which 0.2.0 drops by default, so ask for it explicitly.
      final alerts =
          parseAlerts(fixtureJson('mixed_alerts'), includeNonActual: true);
      final testMessage =
          alerts.firstWhere((WeatherAlert a) => a.event == 'Test Message');

      expect(testMessage.onset, isNotNull);
      expect(testMessage.onset, DateTime.utc(2026, 12, 5, 1, 3, 32));
    });

    test('an alert with no onset at all sorts last within its severity', () {
      // Null-first is the default for a naive comparator and is exactly
      // wrong here: an alert with no timing should not outrank one that
      // starts in ten minutes.
      const withOnset = WeatherAlert(
        id: 'a',
        event: 'Flood Warning',
        severity: AlertSeverity.severe,
        urgency: AlertUrgency.expected,
        certainty: AlertCertainty.likely,
      );
      final dated = WeatherAlert(
        id: 'b',
        event: 'Winter Storm Warning',
        severity: AlertSeverity.severe,
        urgency: AlertUrgency.expected,
        certainty: AlertCertainty.likely,
        onset: DateTime.utc(2026, 12, 5),
      );

      final sorted = <WeatherAlert>[withOnset, dated]
        ..sort(WeatherAlert.compare);
      expect(sorted.first.id, 'b');
      expect(sorted.last.id, 'a');
    });

    test('includes a mix of winter and non-winter events', () {
      final events = parseAlerts(fixtureJson('mixed_alerts'))
          .map((WeatherAlert a) => a.event)
          .toSet();

      expect(events.any((String e) => e.contains('Winter')), isTrue);
      expect(events.any((String e) => e.contains('Flood')), isTrue);
    });

    test('an empty alert collection parses to an empty list', () {
      expect(parseAlerts(fixtureJson('denver_alerts')), isEmpty);
    });

    test('unrecognised severity becomes unknown rather than throwing', () {
      final alerts = parseAlerts(<String, dynamic>{
        'features': <dynamic>[
          <String, dynamic>{
            'properties': <String, dynamic>{
              'id': 'x',
              'event': 'Zombie Warning',
              'severity': 'Catastrophic',
            },
          },
        ],
      });

      expect(alerts.single.severity, AlertSeverity.unknown);
      expect(alerts.single.urgency, AlertUrgency.unknown);
    });
  });

  group('points', () {
    test('parses grid URLs and relative location', () {
      final points = parsePoints(fixtureJson('fairbanks_points'));

      expect(points.forecastUrl, contains('/gridpoints/AFG/'));
      expect(points.forecastHourlyUrl, endsWith('/forecast/hourly'));
      expect(points.observationStationsUrl, endsWith('/stations'));
      expect(points.gridId, 'AFG');
      expect(points.timeZone, 'America/Anchorage');
      expect(points.hasGrid, isTrue);
    });

    test('a 200 response with a null grid is not coverage', () {
      // American Samoa returns HTTP 200 from /points with every grid
      // field null. Treating 200 as proof of coverage would then produce
      // a report that silently has no weather in it.
      final points = parsePoints(fixtureJson('pagopago_points'));

      expect(points.timeZone, 'Pacific/Pago_Pago');
      expect(points.gridId, isNull);
      expect(points.forecastUrl, isNull);
      expect(points.hasGrid, isFalse);
    });

    test('parses station identifiers in order', () {
      final stations = parseStationIds(fixtureJson('honolulu_stations'));

      expect(stations, isNotEmpty);
      expect(stations.first, 'PHNL');
      expect(stations, contains('PHNG'));
    });
  });

  group('unit conversion', () {
    test('celsius to fahrenheit', () {
      expect(celsiusToFahrenheit(0), 32);
      expect(celsiusToFahrenheit(100), 212);
      expect(celsiusToFahrenheit(-40), -40);
      expect(celsiusToFahrenheit(null), isNull);
    });

    test('km/h to mph', () {
      expect(kmhToMph(100), closeTo(62.137, 0.001));
      expect(kmhToMph(null), isNull);
    });

    test('unit codes are honoured rather than assumed', () {
      // The field is documented as unit-tagged, so a degF payload must
      // not be converted a second time.
      expect(temperatureToFahrenheit(50, 'wmoUnit:degF'), 50);
      expect(temperatureToFahrenheit(10, 'wmoUnit:degC'), 50);
      expect(speedToMph(10, 'wmoUnit:m_s-1'), closeTo(22.369, 0.001));
      expect(speedToMph(10, 'wmoUnit:km_h-1'), closeTo(6.214, 0.001));
    });

    test('compass directions', () {
      expect(degreesToCompass(0), 'N');
      expect(degreesToCompass(90), 'E');
      expect(degreesToCompass(180), 'S');
      expect(degreesToCompass(270), 'W');
      expect(degreesToCompass(320), 'NW');
      expect(degreesToCompass(359), 'N');
      expect(degreesToCompass(null), isNull);
    });
  });
}
