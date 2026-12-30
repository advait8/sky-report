/// Small readers for NWS JSON.
///
/// NWS routinely sends `"value": null` for fields it has no data for, and
/// occasionally omits a field entirely. Every reader here answers null in
/// both cases rather than throwing, so a thin payload produces a thin
/// model instead of a failed report.
library;

/// Reads [value] as a JSON object, or null.
Map<String, dynamic>? asMap(Object? value) =>
    value is Map<String, dynamic> ? value : null;

/// Reads [value] as a JSON array, or null.
List<dynamic>? asList(Object? value) => value is List<dynamic> ? value : null;

/// Reads [value] as a string, treating blank as absent.
String? asString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Reads [value] as a string exactly as sent, treating blank as absent.
///
/// Unlike [asString] nothing is trimmed, so NWS's hard-wrapped alert
/// text keeps every line break and space it was issued with.
String? asVerbatimString(Object? value) {
  if (value is! String) return null;
  return value.trim().isEmpty ? null : value;
}

/// Reads [value] as a list of non-blank strings, or an empty list.
List<String> asStringList(Object? value) => List<String>.unmodifiable(
    (asList(value) ?? const <dynamic>[]).map(asString).whereType<String>());

/// Reads a JSON object of string lists, such as CAP `parameters`, into an
/// unmodifiable map. Entries whose value is not a list are skipped.
Map<String, List<String>> asStringListMap(Object? value) {
  final map = asMap(value);
  if (map == null) return const <String, List<String>>{};
  return Map<String, List<String>>.unmodifiable(<String, List<String>>{
    for (final entry in map.entries)
      if (entry.value is List<dynamic>)
        entry.key: List<String>.unmodifiable(
            (entry.value as List<dynamic>).whereType<String>()),
  });
}

/// Reads [value] as a double, accepting a numeric string.
double? asDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

/// Reads [value] as an int, accepting a numeric string.
int? asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

/// Reads [value] as a bool, accepting `"true"`/`"false"`.
bool? asBool(Object? value) {
  if (value is bool) return value;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    if (lower == 'true') return true;
    if (lower == 'false') return false;
  }
  return null;
}

/// Reads [value] as an ISO-8601 timestamp, normalised to UTC.
///
/// NWS sends offsets rather than `Z` (`2026-12-04T17:14:00-05:00`), which
/// `DateTime.parse` handles; anything unparseable becomes null.
DateTime? asUtcDateTime(Object? value) {
  final text = asString(value);
  if (text == null) return null;
  return DateTime.tryParse(text)?.toUtc();
}

/// Reads the `value` out of an NWS unit-tagged quantity object.
///
/// Shape: `{"unitCode": "wmoUnit:degC", "value": 6}`, where `value` is
/// very often null.
double? quantityValue(Object? quantity) => asDouble(asMap(quantity)?['value']);

/// Reads the `unitCode` out of an NWS unit-tagged quantity object.
String? quantityUnit(Object? quantity) =>
    asString(asMap(quantity)?['unitCode']);

/// Reads an ISO-8601 duration's leading hour count. NWS uses these for
/// forecast period durations in some payloads.
Duration? asIso8601Duration(Object? value) {
  final text = asString(value);
  if (text == null || !text.startsWith('PT')) return null;
  final match = RegExp(r'PT(?:(\d+)H)?(?:(\d+)M)?').firstMatch(text);
  if (match == null) return null;
  final hours = int.tryParse(match.group(1) ?? '') ?? 0;
  final minutes = int.tryParse(match.group(2) ?? '') ?? 0;
  if (hours == 0 && minutes == 0) return null;
  return Duration(hours: hours, minutes: minutes);
}
