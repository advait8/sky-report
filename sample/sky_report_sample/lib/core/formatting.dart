/// Formatting helpers bound to a report's own time zone.
library;

import 'package:intl/intl.dart';
import 'package:sky_report/sky_report.dart';

import '../l10n/app_localizations.dart';

/// Formats values for display in the location's local time.
///
/// Everything `sky_report` returns is UTC, and the device's zone is the
/// wrong one whenever the user is looking at another town. This wrapper
/// makes using the report's zone the path of least resistance.
class SkyFormat {
  /// Creates a [SkyFormat] bound to [report].
  SkyFormat(this.report, {String? locale})
      : _time = DateFormat.jm(locale),
        _weekday = DateFormat.E(locale),
        _monthDay = DateFormat.MMMd(locale);

  /// The report whose zone is used for every conversion.
  final SkyReport report;

  final DateFormat _time;
  final DateFormat _weekday;
  final DateFormat _monthDay;

  /// `4:56 PM` in the location's zone, or an em dash for null.
  String time(DateTime? utc) =>
      utc == null ? '—' : _time.format(report.toLocal(utc));

  /// `Sat` in the location's zone.
  String weekday(DateTime utc) => _weekday.format(report.toLocal(utc));

  /// `Jan 23` in the location's zone.
  String monthDay(DateTime utc) => _monthDay.format(report.toLocal(utc));

  /// Whether [utc] falls on the same local day as the report.
  bool isToday(DateTime utc) {
    final local = report.toLocal(utc);
    final today = report.sun.date;
    return local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
  }

  /// `4h 29m`, or `29m` when under an hour.
  static String duration(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes % 60;
    if (hours == 0) return '${minutes}m';
    return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  }

  /// `4m 55s`, always positive — the caller supplies the direction.
  static String durationPrecise(Duration value) {
    final seconds = value.inSeconds.abs();
    final minutes = seconds ~/ 60;
    if (minutes == 0) return '${seconds}s';
    return '${minutes}m ${(seconds % 60).toString().padLeft(2, '0')}s';
  }

  /// `9°` — rounded, no unit, for dense rows.
  static String degrees(double? fahrenheit) =>
      fahrenheit == null ? '—' : '${fahrenheit.round()}°';

  /// `9°F` — rounded, with unit.
  static String temperature(double? fahrenheit) =>
      fahrenheit == null ? '—' : '${fahrenheit.round()}°F';

  /// `NNW 12 mph`, or `Calm` below 1 mph.
  static String? wind(CurrentConditions conditions, String calmLabel) {
    final speed = conditions.windSpeedMph;
    if (speed == null) return null;
    if (speed < 1) return calmLabel;
    final direction = conditions.windDirectionCompass;
    final rounded = '${speed.round()} mph';
    return direction == null ? rounded : '$direction $rounded';
  }

  /// `12° above horizon, SW`, or `8° below horizon`.
  static String position(AppLocalizations l10n, SkyPosition position) {
    final altitude = position.altitude.round();
    return altitude < 0
        ? l10n.positionBelow(-altitude)
        : l10n.positionAbove(altitude, degreesToCompass(position.azimuth)!);
  }

  /// `81%`.
  static String? percent(double? value) =>
      value == null ? null : '${value.round()}%';
}
