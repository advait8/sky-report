// Scratch harness: prints computed sun values so they can be checked
// against published almanac data before being frozen into assertions.
// Not part of the package API.
import 'package:sky_report/sky_report.dart';

void main() {
  final cases = <String, (double, double, List<String>)>{
    'Fairbanks': (
      64.84,
      -147.72,
      <String>[
        '2026-12-21',
        '2026-06-21',
        '2026-03-20',
        '2026-09-22',
      ]
    ),
    'Utqiagvik': (
      71.29,
      -156.79,
      <String>[
        '2026-12-04',
        '2026-06-21',
        '2026-11-18',
        '2026-11-19',
        '2026-01-22',
        '2026-01-23',
        '2026-05-10',
        '2026-05-11',
      ]
    ),
    'Adak': (51.88, -176.65, <String>['2026-12-04', '2026-06-21']),
    'Honolulu': (21.31, -157.86, <String>['2026-12-21', '2026-06-21']),
    'Miami': (25.76, -80.19, <String>['2026-12-21']),
    'Seattle': (47.61, -122.33, <String>['2026-12-21', '2026-06-21']),
    'Denver': (39.74, -104.99, <String>['2026-12-21']),
    'NewYork': (40.71, -74.01, <String>['2026-12-21', '2026-06-21']),
    'Guam': (13.44, 144.79, <String>['2026-12-21', '2026-06-21']),
    'PagoPago': (-14.28, -170.70, <String>['2026-12-21', '2026-06-21']),
    'SanJuan': (18.47, -66.11, <String>['2026-12-21']),
  };

  for (final entry in cases.entries) {
    final (lat, lon, dates) = entry.value;
    final location = SkyLocation(lat: lat, lon: lon, name: entry.key);
    final zone = resolveTimeZone(lat: lat, lon: lon);
    final sky = Sky(userAgent: 'verify/1.0 (dev@example.com)');
    print('\n=== ${entry.key}  ($lat, $lon)  $zone');

    for (final date in dates) {
      final parsed = DateTime.parse(date);
      final sun = sky.sunFor(location.withTimeZone(zone), parsed);
      String local(DateTime? utc) =>
          utc == null ? '—' : _hhmm(toZone(utc, zone));
      final h = sun.dayLength.inHours;
      final m = sun.dayLength.inMinutes % 60;
      final changeSeconds = sun.dayLengthChange.inSeconds;
      final sign = changeSeconds < 0 ? '-' : '+';
      final abs = changeSeconds.abs();
      print('  $date ${sun.kind.name.padRight(12)} '
          'rise=${local(sun.sunrise).padRight(5)} '
          'set=${local(sun.sunset).padRight(5)} '
          'noon=${local(sun.solarNoon).padRight(5)} '
          'civil=${local(sun.civilDawn)}/${local(sun.civilDusk)} '
          'len=${h}h${m.toString().padLeft(2, '0')}m '
          'delta=$sign${abs ~/ 60}m${(abs % 60).toString().padLeft(2, '0')}s');
      if (sun.nextSunrise != null) {
        print('       nextSunrise=${toZone(sun.nextSunrise!, zone)}');
      }
      if (sun.nextSunset != null) {
        print('       nextSunset=${toZone(sun.nextSunset!, zone)}');
      }
    }
    sky.close();
  }
}

String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
