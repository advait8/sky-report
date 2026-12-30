/// Resolving a location to an IANA time zone, and converting into it.
///
/// Device local time is the wrong answer whenever someone is looking at a
/// town they are not standing in, so everything this package returns is
/// UTC and callers convert explicitly.
library;

import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

bool _initialised = false;

/// Loads the embedded IANA database. Safe to call repeatedly.
///
/// The database ships as Dart code inside `package:timezone`, so this does
/// no file or network I/O and works under plain `dart test`.
void ensureTimeZonesInitialised() {
  if (_initialised) return;
  tzdata.initializeTimeZones();
  _initialised = true;
}

/// Zone used west of [kAleutianBoundaryLon] in Alaska.
const String kAleutianZone = 'America/Adak';

/// Zone used for the rest of Alaska.
const String kAlaskaZone = 'America/Anchorage';

/// The Hawaii–Aleutian / Alaska time zone boundary, 169°30′W.
const double kAleutianBoundaryLon = -169.5;

/// Resolves the IANA zone for a point.
///
/// [nwsTimeZone] is the value NWS returned from `/points`, when there was
/// one. It is preferred, but **not** trusted unconditionally: NWS reports
/// a zone for the containing forecast office rather than the point, and
/// gets it wrong at two boundaries we care about.
///
/// * Adak (51.88, −176.65) is reported as `America/Anchorage`. Adak keeps
///   Hawaii–Aleutian time; trusting NWS puts it an hour off.
/// * San Juan (18.47, −66.11) is reported as `America/New_York`. Puerto
///   Rico is AST year round and does not observe DST, so the NWS value is
///   right in summer and an hour off all winter — an error that would only
///   show up seasonally.
///
/// Both are corrected geographically below. Anything else falls through to
/// the NWS value, and then to a longitude rule if that is missing too.
String resolveTimeZone({
  required double lat,
  required double lon,
  String? nwsTimeZone,
}) {
  // Western Aleutians: Hawaii–Aleutian time, regardless of what NWS says.
  if (lat >= 50 && lat <= 56 && lon <= kAleutianBoundaryLon && lon >= -180) {
    return kAleutianZone;
  }
  // Puerto Rico and the US Virgin Islands: AST, no DST.
  if (lat >= 17.5 && lat <= 18.8 && lon >= -67.6 && lon <= -64.4) {
    return 'America/Puerto_Rico';
  }

  final reported = nwsTimeZone?.trim();
  if (reported != null && reported.isNotEmpty && _isKnownZone(reported)) {
    return reported;
  }

  return _zoneFromLongitude(lat: lat, lon: lon);
}

bool _isKnownZone(String name) {
  ensureTimeZonesInitialised();
  try {
    tz.getLocation(name);
    return true;
  } on tz.LocationNotFoundException {
    return false;
  }
}

/// Coarse fallback when NWS gave us nothing usable.
String _zoneFromLongitude({required double lat, required double lon}) {
  if (lat >= 50 && lat <= 72 && lon <= -129 && lon >= -180) {
    return lon <= kAleutianBoundaryLon ? kAleutianZone : kAlaskaZone;
  }
  if (lat >= 18 && lat <= 23 && lon >= -161 && lon <= -154) {
    return 'Pacific/Honolulu';
  }
  if (lon >= 144 && lon <= 147 && lat >= 13 && lat <= 21) {
    return 'Pacific/Guam';
  }
  if (lat < 0 && lon >= -173 && lon <= -168) {
    return 'Pacific/Pago_Pago';
  }
  // Continental US, by nominal offset.
  if (lon >= -125 && lon < -115) return 'America/Los_Angeles';
  if (lon >= -115 && lon < -101) return 'America/Denver';
  if (lon >= -101 && lon < -87) return 'America/Chicago';
  if (lon >= -87 && lon <= -66) return 'America/New_York';
  return 'UTC';
}

/// Converts [utc] into [zone]. Returns UTC unchanged for an unknown zone.
DateTime toZone(DateTime utc, String zone) {
  ensureTimeZonesInitialised();
  try {
    return tz.TZDateTime.from(utc.toUtc(), tz.getLocation(zone));
  } on tz.LocationNotFoundException {
    return utc.toUtc();
  }
}

/// The UTC instant at which the local calendar day [year]-[month]-[day]
/// begins in [zone].
///
/// Handles spring-forward days where local midnight does not exist by
/// taking whatever instant the zone maps that wall time to.
DateTime startOfLocalDayUtc({
  required int year,
  required int month,
  required int day,
  required String zone,
}) =>
    localTimeUtc(DateTime.utc(year, month, day), zone);

/// The UTC instant of [hour] o'clock in [zone] on the calendar date [date].
///
/// Only [date]'s year, month and day are read. An unknown [zone] is UTC.
DateTime localTimeUtc(DateTime date, String zone, {int hour = 0}) {
  ensureTimeZonesInitialised();
  final tz.Location location;
  try {
    location = tz.getLocation(zone);
  } on tz.LocationNotFoundException {
    return DateTime.utc(date.year, date.month, date.day, hour);
  }
  return tz.TZDateTime(location, date.year, date.month, date.day, hour).toUtc();
}

/// The UTC half-open interval covering the local calendar day [date].
///
/// 23 or 25 hours long where the clocks change.
(DateTime, DateTime) localDayUtc(DateTime date, String zone) => (
      localTimeUtc(date, zone),
      localTimeUtc(DateTime.utc(date.year, date.month, date.day + 1), zone),
    );

/// The local calendar date, as a UTC-midnight [DateTime], for an instant.
///
/// The returned value carries only year/month/day: it is a date label, not
/// a point in time, and must not be treated as one.
DateTime localDateOf(DateTime utc, String zone) {
  final local = toZone(utc, zone);
  return DateTime.utc(local.year, local.month, local.day);
}
