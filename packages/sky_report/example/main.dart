// Prints a report for a spread of US locations.
//
// Run with:
//   dart run example/main.dart
//
// This example hits the live api.weather.gov. Replace the contact address
// in the User-Agent with your own before running it.
import 'package:sky_report/sky_report.dart';

const String userAgent = 'sky_report-example/0.1 (you@example.gov)';

final List<SkyLocation> locations = <SkyLocation>[
  SkyLocation(lat: 64.84, lon: -147.72, name: 'Fairbanks, AK'),
  SkyLocation(lat: 71.29, lon: -156.79, name: 'Utqiaġvik, AK'),
  SkyLocation(lat: 51.88, lon: -176.65, name: 'Adak, AK'),
  SkyLocation(lat: 47.61, lon: -122.33, name: 'Seattle, WA'),
  SkyLocation(lat: 41.88, lon: -87.63, name: 'Chicago, IL'),
  SkyLocation(lat: 25.76, lon: -80.19, name: 'Miami, FL'),
  SkyLocation(lat: 21.31, lon: -157.86, name: 'Honolulu, HI'),
  SkyLocation(lat: 18.47, lon: -66.11, name: 'San Juan, PR'),
  SkyLocation(lat: 13.44, lon: 144.79, name: 'Hagåtña, GU'),
];

Future<void> main() async {
  final sky = Sky(userAgent: userAgent, cache: SkyCache.memory());

  try {
    for (final location in locations) {
      final report = await sky.report(location);
      _printReport(sky, report);
    }
  } finally {
    sky.close();
  }
}

void _printReport(Sky sky, SkyReport report) {
  final sun = report.sun;
  final weather = report.weather;

  print('');
  print('═══ ${report.location.name} '
      '(${report.location.coordinateKey})  ${report.timeZone}');

  // --- sun ---
  switch (sun.kind) {
    case SunDayKind.polarNight:
      final next = sun.nextSunrise;
      print('  Sun      polar night — no sunrise today');
      if (next != null) {
        print('           sun returns ${_date(report, next)} '
            'at ${_time(report, next)}');
      }
    case SunDayKind.midnightSun:
      final next = sun.nextSunset;
      print('  Sun      midnight sun — the sun does not set');
      if (next != null) {
        print('           first sunset ${_date(report, next)} '
            'at ${_time(report, next)}');
      }
    case SunDayKind.riseOnly:
      print('  Sun      rises ${_time(report, sun.sunrise)}, does not set');
    case SunDayKind.setOnly:
      print('  Sun      sets ${_time(report, sun.sunset)}, did not rise');
    case SunDayKind.normal:
      print('  Sun      ${_time(report, sun.sunrise)} → '
          '${_time(report, sun.sunset)}   '
          '(${_duration(sun.dayLength)} of daylight)');
  }
  print('           solar noon ${_time(report, sun.solarNoon)}   '
      'civil ${_time(report, sun.civilDawn)}–'
      '${_time(report, sun.civilDusk)}');
  print('           ${_change(sun.dayLengthChange)} vs yesterday');

  // --- moon ---
  final moon = report.moon;
  if (moon != null) {
    final lit = (moon.illuminatedFraction * 100).round();
    print('  Moon     ${_phase(moon.phase)}, $lit% lit, '
        '${moon.isWaxing ? 'waxing' : 'waning'}');
    switch (moon.kind) {
      case MoonDayKind.neverRises:
        print('           below the horizon all day, '
            'rises ${_dateTime(report, moon.nextMoonrise)}');
      case MoonDayKind.neverSets:
        print('           above the horizon all day, '
            'sets ${_dateTime(report, moon.nextMoonset)}');
      case MoonDayKind.onlyRise:
        print('           rises ${_time(report, moon.moonrise)}, '
            'sets ${_dateTime(report, moon.nextMoonset)}');
      case MoonDayKind.onlySet:
        print('           sets ${_time(report, moon.moonset)}, '
            'rises ${_dateTime(report, moon.nextMoonrise)}');
      case MoonDayKind.normal:
        print('           rises ${_time(report, moon.moonrise)}, '
            'sets ${_time(report, moon.moonset)}');
    }
  }
  final moonNow = sky.moonPositionAt(report.location, report.generatedAt);
  final sunNow = sky.sunPositionAt(report.location, report.generatedAt);
  print('  Sky now  sun ${_position(sunNow)}   moon ${_position(moonNow)}');

  // --- weather ---
  switch (weather.status) {
    case WeatherStatus.unavailable:
      print('  Weather  unavailable — ${weather.error?.message}');
      return;
    case WeatherStatus.stale:
      print('  Weather  (cached, fetched ${_time(report, weather.fetchedAt)})');
    case WeatherStatus.fresh:
      break;
  }

  final current = weather.current;
  if (current != null) {
    final feels = current.feelsLikeF;
    print('  Now      ${_temp(current.temperatureF)}'
        '${feels == null ? '' : ' (feels ${_temp(feels)})'}'
        '  ${current.shortDescription ?? ''}'
        '  wind ${_wind(current)}');
    print('           ${current.stationName ?? current.stationId}, '
        'observed ${_time(report, current.observedAt)}');
  }

  final hourly = weather.hourly.take(3).toList();
  if (hourly.isNotEmpty) {
    final summary = hourly
        .map((ForecastPeriod p) =>
            '${_time(report, p.startTime)} ${_temp(p.temperature)}')
        .join('  ');
    print('  Next     $summary');
  }

  for (final period in weather.daily.take(2)) {
    print('  ${(period.name ?? '').padRight(8).substring(0, 8)} '
        '${_temp(period.temperature)}  ${period.shortForecast ?? ''}');
  }

  if (weather.alerts.isEmpty) {
    print('  Alerts   none active');
  } else {
    for (final alert in weather.alerts) {
      print('  ⚠ ${alert.severity.name.toUpperCase()}  ${alert.event}');
      if (alert.headline != null) print('           ${alert.headline}');
    }
  }
}

String _time(SkyReport report, DateTime? utc) {
  if (utc == null) return '--:--';
  final local = report.toLocal(utc);
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

String _date(SkyReport report, DateTime utc) {
  const months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final local = report.toLocal(utc);
  return '${months[local.month - 1]} ${local.day}';
}

String _dateTime(SkyReport report, DateTime? utc) =>
    utc == null ? '--' : '${_date(report, utc)} at ${_time(report, utc)}';

/// `waxingGibbous` as `waxing gibbous`.
String _phase(MoonPhase phase) => phase.name
    .replaceAllMapped(RegExp('[A-Z]'), (Match m) => ' ${m[0]!.toLowerCase()}');

String _position(SkyPosition p) =>
    '${p.altitude.round()}° high at ${p.azimuth.round()}° '
    '${degreesToCompass(p.azimuth)}';

String _duration(Duration d) =>
    '${d.inHours}h ${(d.inMinutes % 60).toString().padLeft(2, '0')}m';

String _change(Duration d) {
  final seconds = d.inSeconds;
  final sign = seconds < 0 ? '−' : '+';
  final abs = seconds.abs();
  return '$sign${abs ~/ 60}m ${(abs % 60).toString().padLeft(2, '0')}s';
}

String _temp(double? f) => f == null ? '--°F' : '${f.round()}°F';

String _wind(CurrentConditions c) {
  final speed = c.windSpeedMph;
  if (speed == null) return 'unknown';
  if (speed < 1) return 'calm';
  return '${c.windDirectionCompass ?? ''} ${speed.round()} mph'.trim();
}
