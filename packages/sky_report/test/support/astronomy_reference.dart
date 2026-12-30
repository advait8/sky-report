/// Loads the Swiss Ephemeris values that `tool/astronomy_reference.py`
/// recorded, and matchers for comparing against them.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:sky_report/sky_report.dart';
import 'package:test/test.dart';

typedef Event = ({DateTime time, bool isRising});
typedef Phase = ({String name, DateTime time});
typedef PlaceSample = ({SkyPosition moon, SkyPosition sun});
typedef Sample = ({
  DateTime at,
  double phaseFraction,
  double illuminated,
  Map<String, PlaceSample> places,
});

typedef _Json = Map<String, dynamic>;

class AstronomyReference {
  AstronomyReference._(_Json json)
      : places = <ReferencePlace>[
          for (final e in (json['places'] as _Json).entries)
            ReferencePlace._(e.key, e.value as _Json),
        ],
        phases = <Phase>[
          for (final p
              in (json['phases'] as List<dynamic>).cast<List<dynamic>>())
            (name: p[0] as String, time: DateTime.parse(p[1] as String)),
        ],
        samples = <Sample>[
          for (final s in (json['samples'] as List<dynamic>).cast<_Json>())
            (
              at: DateTime.parse(s['at'] as String),
              phaseFraction: (s['phaseFraction'] as num).toDouble(),
              illuminated: (s['illuminated'] as num).toDouble(),
              places: <String, PlaceSample>{
                for (final e in (s['places'] as _Json).entries)
                  e.key: (
                    moon: _position(e.value as _Json, 'moon'),
                    sun: _position(e.value as _Json, 'sun'),
                  ),
              },
            ),
        ];

  factory AstronomyReference.load() => AstronomyReference._(
        jsonDecode(
          File('test/fixtures/astronomy_reference.json').readAsStringSync(),
        ) as _Json,
      );

  final List<ReferencePlace> places;
  final List<Phase> phases;
  final List<Sample> samples;

  ReferencePlace place(String name) =>
      places.firstWhere((ReferencePlace p) => p.name == name);

  static SkyPosition _position(_Json json, String body) {
    final values = (json[body] as List<dynamic>).cast<num>();
    return SkyPosition(
      altitude: values[0].toDouble(),
      azimuth: values[1].toDouble(),
    );
  }
}

class ReferencePlace {
  ReferencePlace._(this.name, _Json json)
      : location = SkyLocation(
          lat: (json['lat'] as num).toDouble(),
          lon: (json['lon'] as num).toDouble(),
        ),
        moon = _events(json['moon']),
        sun = _events(json['sun']);

  final String name;
  final SkyLocation location;

  /// Every rise and set of 2026, in order.
  final List<Event> moon;
  final List<Event> sun;

  String get zone => resolveTimeZone(lat: location.lat, lon: location.lon);

  /// The events of [all] on the local calendar day [date].
  List<Event> on(DateTime date, List<Event> all) =>
      all.where((Event e) => localDateOf(e.time, zone) == date).toList();

  /// The UTC instant at which the local calendar day [date] ends.
  DateTime endOf(DateTime date) => startOfLocalDayUtc(
        year: date.year,
        month: date.month,
        day: date.day + 1,
        zone: zone,
      );

  /// Unix seconds, negative for a set.
  static List<Event> _events(Object? json) => <Event>[
        for (final seconds in (json! as List<dynamic>).cast<int>())
          (
            time: DateTime.fromMillisecondsSinceEpoch(
              seconds.abs() * 1000,
              isUtc: true,
            ),
            isRising: seconds > 0,
          ),
      ];
}

/// Matches a time within [seconds] of [expected], or null if that is null.
Matcher closeToTime(DateTime? expected, int seconds) => expected == null
    ? isNull
    : predicate<DateTime?>(
        (DateTime? actual) =>
            actual != null &&
            actual.isUtc &&
            actual.difference(expected).inSeconds.abs() <= seconds,
        'within $seconds s of $expected',
      );

/// Matches a position within [degrees] of [expected], up and sideways.
///
/// Azimuth lines meet overhead, so an azimuth difference is scaled to the
/// distance it covers on the sky.
Matcher closeToPosition(SkyPosition expected, double degrees) =>
    predicate<SkyPosition>(
      (SkyPosition actual) {
        final azimuth = (actual.azimuth - expected.azimuth + 180) % 360 - 180;
        return (actual.altitude - expected.altitude).abs() <= degrees &&
            azimuth.abs() * math.cos(expected.altitude * math.pi / 180) <=
                degrees;
      },
      'within $degrees° of $expected',
    );
