/// Fakes and builders shared by the tests.
library;

import 'package:sky_report/sky_report.dart';
import 'package:sky_report_sample/features/sky/data/geocoding_repository.dart';
import 'package:sky_report_sample/features/sky/data/models/place.dart';
import 'package:sky_report_sample/features/sky/data/sky_repository.dart';

/// A geocoder that returns whatever the test tells it to.
class FakeGeocodingRepository implements GeocodingRepository {
  /// Creates a [FakeGeocodingRepository].
  FakeGeocodingRepository({this.results = const <Place>[], this.error});

  /// Results to return from [search].
  List<Place> results;

  /// If set, [search] throws this instead.
  GeocodingException? error;

  /// Queries received, in order.
  final List<String> queries = <String>[];

  @override
  Future<List<Place>> search(String query) async {
    queries.add(query);
    final failure = error;
    if (failure != null) throw failure;
    return results;
  }
}

/// A report source that returns a canned report.
class FakeSkyRepository implements SkyRepository {
  /// Creates a [FakeSkyRepository].
  FakeSkyRepository({SkyReport? result, this.error})
      : result = result ?? buildReport();

  /// The report to return.
  SkyReport result;

  /// If set, [report] throws this instead.
  Object? error;

  /// Places requested, in order.
  final List<Place> requested = <Place>[];

  @override
  Future<SkyReport> report(Place place) async {
    requested.add(place);
    final failure = error;
    if (failure != null) throw failure;
    return result;
  }
}

/// Fairbanks, for tests that just need somewhere real.
const Place fairbanks = Place(
  name: 'Fairbanks',
  admin: 'Alaska',
  country: 'United States',
  kind: 'city',
  latitude: 64.8378,
  longitude: -147.7166,
);

/// Another Fairbanks, to exercise disambiguation.
const Place fairbanksWisconsin = Place(
  name: 'Town of Fairbanks',
  admin: 'Wisconsin',
  country: 'United States',
  kind: 'city',
  latitude: 44.7074,
  longitude: -89.0423,
);

/// Builds a report for tests.
SkyReport buildReport({
  SunDayKind kind = SunDayKind.normal,
  WeatherStatus status = WeatherStatus.fresh,
  List<WeatherAlert> alerts = const <WeatherAlert>[],
  SkyError? error,
  CurrentConditions? current,
  String zone = 'America/Anchorage',
  MoonDay? moon,
}) {
  final generatedAt = DateTime.utc(2026, 12, 5, 1);
  return SkyReport(
    location: SkyLocation(
      lat: 64.84,
      lon: -147.72,
      name: 'Fairbanks',
      timeZone: zone,
    ),
    sun: SunDay(
      date: DateTime.utc(2026, 12, 4),
      kind: kind,
      sunrise: kind == SunDayKind.normal || kind == SunDayKind.riseOnly
          ? DateTime.utc(2026, 12, 4, 19, 26)
          : null,
      sunset: kind == SunDayKind.normal || kind == SunDayKind.setOnly
          ? DateTime.utc(2026, 12, 4, 23, 56)
          : null,
      solarNoon: DateTime.utc(2026, 12, 4, 21, 41),
      civilDawn: DateTime.utc(2026, 12, 4, 18, 9),
      civilDusk: DateTime.utc(2026, 12, 5, 1, 12),
      dayLength: switch (kind) {
        SunDayKind.polarNight => Duration.zero,
        SunDayKind.midnightSun => const Duration(hours: 24),
        _ => const Duration(hours: 4, minutes: 29),
      },
      dayLengthChange: const Duration(seconds: -295),
      nextSunrise: kind == SunDayKind.polarNight
          ? DateTime.utc(2027, 1, 23, 22, 32)
          : null,
      nextSunset: kind == SunDayKind.midnightSun
          ? DateTime.utc(2026, 8, 3, 10, 4)
          : null,
    ),
    moon: moon ?? buildMoon(),
    weather: status == WeatherStatus.unavailable
        ? WeatherResult.unavailable(
            fetchedAt: generatedAt,
            error: error ?? const OutOfCoverageError(),
          )
        : WeatherResult(
            status: status,
            fetchedAt: generatedAt,
            error: error,
            current: current ??
                CurrentConditions(
                  stationId: 'PAFA',
                  stationName: 'Fairbanks International Airport',
                  observedAt: DateTime.utc(2026, 12, 5, 0, 50),
                  temperatureC: -14,
                  temperatureF: 6.8,
                  windSpeedKmh: 0,
                  windSpeedMph: 0,
                  windDirectionDegrees: 320,
                  windDirectionCompass: 'NW',
                  relativeHumidity: 77,
                  shortDescription: 'Mostly Cloudy',
                ),
            hourly: <ForecastPeriod>[
              ForecastPeriod(
                number: 1,
                startTime: DateTime.utc(2026, 12, 5, 1),
                endTime: DateTime.utc(2026, 12, 5, 2),
                isDaytime: false,
                temperature: 5,
                temperatureUnit: 'F',
                shortForecast: 'Light Snow',
              ),
            ],
            daily: <ForecastPeriod>[
              ForecastPeriod(
                number: 1,
                name: 'Tonight',
                startTime: DateTime.utc(2026, 12, 5, 1),
                endTime: DateTime.utc(2026, 12, 5, 15),
                isDaytime: false,
                temperature: -1,
                temperatureUnit: 'F',
                shortForecast: 'Light Snow Likely',
              ),
            ],
            alerts: alerts,
          ),
    generatedAt: generatedAt,
  );
}

/// Builds a moon for tests. The times are Fairbanks' on 2026-12-04.
MoonDay buildMoon({
  MoonDayKind kind = MoonDayKind.normal,
  MoonPhase phase = MoonPhase.waningCrescent,
  double phaseFraction = 0.87,
  double illuminatedFraction = 0.16,
  DateTime? principalPhaseAt,
  DateTime? moonrise,
  DateTime? moonset,
}) {
  final rises = kind == MoonDayKind.normal || kind == MoonDayKind.onlyRise;
  final sets = kind == MoonDayKind.normal || kind == MoonDayKind.onlySet;
  return MoonDay(
    date: DateTime.utc(2026, 12, 4),
    kind: kind,
    instant: DateTime.utc(2026, 12, 5, 1),
    phase: phase,
    phaseFraction: phaseFraction,
    illuminatedFraction: illuminatedFraction,
    principalPhaseAt: principalPhaseAt,
    moonrise: rises ? moonrise ?? DateTime.utc(2026, 12, 4, 14, 10) : null,
    moonset: sets ? moonset ?? DateTime.utc(2026, 12, 4, 22, 13) : null,
    nextMoonrise: rises ? null : DateTime.utc(2026, 12, 6, 16, 30),
    nextMoonset: sets ? null : DateTime.utc(2026, 12, 6, 21, 15),
  );
}

/// Builds an alert for tests.
WeatherAlert buildAlert({
  String id = 'alert-1',
  String event = 'Winter Storm Warning',
  AlertSeverity severity = AlertSeverity.severe,
  String? headline = 'Winter Storm Warning in effect',
  AlertResponse response = AlertResponse.unknown,
  DateTime? sent,
  Uri? url,
}) =>
    WeatherAlert(
      id: id,
      event: event,
      severity: severity,
      urgency: AlertUrgency.expected,
      certainty: AlertCertainty.likely,
      headline: headline,
      description: 'Heavy snow expected.',
      instruction: 'Travel could be very difficult.',
      senderName: 'NWS Fairbanks AK',
      onset: DateTime.utc(2026, 12, 5, 3),
      ends: DateTime.utc(2026, 12, 5, 20),
      response: response,
      sent: sent,
      url: url,
    );
