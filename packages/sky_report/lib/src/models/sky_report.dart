/// The combined sun, moon and weather result.
library;

import '../time/time_zones.dart';
import 'moon_day.dart';
import 'sky_location.dart';
import 'sun_day.dart';
import 'weather.dart';

/// Everything this package knows about a location right now.
///
/// The sun and moon are computed on-device and cannot fail for network
/// reasons. The weather half may be partial or absent,
/// which [WeatherResult.status] reports.
///
/// Future sections — aurora from SWPC, air quality — will arrive as new
/// optional named parameters on the constructor and new nullable getters.
/// Because every parameter here is named, that is a non-breaking change
/// for both callers and subclasses.
class SkyReport {
  /// Creates a [SkyReport].
  const SkyReport({
    required this.location,
    required this.sun,
    required this.weather,
    required this.generatedAt,
    this.moon,
  });

  /// The location this describes, including its resolved IANA zone.
  final SkyLocation location;

  /// Sun data for the location's current local day.
  final SunDay sun;

  /// Moon data for the same local day as [sun].
  ///
  /// Always present in a report from `Sky.report`. Null only in a report
  /// built without it, such as one decoded from JSON that 0.2.0 wrote.
  final MoonDay? moon;

  /// Weather data, possibly partial. Never null.
  final WeatherResult weather;

  /// When this report was assembled, in UTC.
  final DateTime generatedAt;

  /// The location's IANA zone, or `UTC` if it could not be resolved.
  String get timeZone => location.timeZone ?? 'UTC';

  /// Converts a UTC instant into the location's own local time.
  ///
  /// Use this rather than `DateTime.toLocal()`: the device's zone is the
  /// wrong one whenever someone is looking at a town they are not in.
  DateTime toLocal(DateTime utc) => toZone(utc, timeZone);

  /// Whether any weather data is present, fresh or stale.
  bool get hasWeather => weather.hasData;

  /// JSON representation, for caching a whole report.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'location': location.toJson(),
        'sun': sun.toJson(),
        if (moon != null) 'moon': moon!.toJson(),
        'weather': weather.toJson(),
        'generatedAt': generatedAt.toIso8601String(),
      };

  /// Rebuilds a [SkyReport] from [json].
  factory SkyReport.fromJson(Map<String, dynamic> json) => SkyReport(
        location:
            SkyLocation.fromJson(json['location'] as Map<String, dynamic>),
        sun: SunDay.fromJson(json['sun'] as Map<String, dynamic>),
        moon: json['moon'] == null
            ? null
            : MoonDay.fromJson(json['moon'] as Map<String, dynamic>),
        weather:
            WeatherResult.fromJson(json['weather'] as Map<String, dynamic>),
        generatedAt: DateTime.parse(json['generatedAt'] as String).toUtc(),
      );

  @override
  String toString() => 'SkyReport(${location.name ?? location.coordinateKey}, '
      '${sun.kind.name}, ${weather.status.name})';
}
