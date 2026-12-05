/// Cache contract and an in-memory implementation.
///
/// The app supplies a Hive-backed implementation; tests and the example
/// use [SkyCache.memory]. Entries are plain JSON so any key-value store
/// can hold them.
library;

import 'dart:convert';

/// How long a cached payload may be replayed after a network failure.
///
/// Past this, a stale payload is worse than nothing and the result
/// degrades to `WeatherStatus.unavailable`.
const Duration kMaxStaleAge = Duration(hours: 12);

/// A cached payload with the metadata needed to judge its age.
class CachedEntry {
  /// Creates a [CachedEntry].
  const CachedEntry({
    required this.key,
    required this.payload,
    required this.storedAt,
    required this.freshFor,
  });

  /// The cache key this was stored under.
  final String key;

  /// The decoded JSON payload.
  final Map<String, dynamic> payload;

  /// When the payload was retrieved from NWS, in UTC.
  final DateTime storedAt;

  /// How long the payload may be served without re-fetching.
  final Duration freshFor;

  /// When the entry stops being fresh.
  DateTime get freshUntil => storedAt.add(freshFor);

  /// Whether the entry may still be served without a network call.
  bool isFresh(DateTime now) => now.toUtc().isBefore(freshUntil);

  /// Whether the entry is too old even to serve as a stale fallback.
  bool isExpired(DateTime now, {Duration maxStale = kMaxStaleAge}) =>
      now.toUtc().difference(storedAt) > maxStale;

  /// Age of the payload at [now].
  Duration ageAt(DateTime now) => now.toUtc().difference(storedAt);

  /// JSON representation, for a persistent cache implementation.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'key': key,
        'payload': payload,
        'storedAt': storedAt.toIso8601String(),
        'freshForMs': freshFor.inMilliseconds,
      };

  /// Rebuilds a [CachedEntry] from [json].
  factory CachedEntry.fromJson(Map<String, dynamic> json) => CachedEntry(
        key: json['key'] as String,
        payload: json['payload'] as Map<String, dynamic>,
        storedAt: DateTime.parse(json['storedAt'] as String).toUtc(),
        freshFor: Duration(milliseconds: json['freshForMs'] as int),
      );

  /// Encodes the entry as a JSON string.
  String encode() => jsonEncode(toJson());

  /// Decodes an entry previously produced by [encode].
  static CachedEntry decode(String source) =>
      CachedEntry.fromJson(jsonDecode(source) as Map<String, dynamic>);

  @override
  String toString() =>
      'CachedEntry($key, storedAt=${storedAt.toIso8601String()})';
}

/// Storage for NWS payloads.
///
/// Implementations must not throw: a cache failure is never a reason for
/// a report to fail. Swallow and return null instead.
abstract class SkyCache {
  /// Allows subclasses to have const constructors.
  const SkyCache();

  /// An in-memory cache. Fine for tests and short-lived processes.
  factory SkyCache.memory() = _MemorySkyCache;

  /// A cache that stores nothing, for callers that want no caching.
  factory SkyCache.none() = _NullSkyCache;

  /// Returns the entry for [key], or null.
  Future<CachedEntry?> get(String key);

  /// Stores [entry] under [key], replacing any existing entry.
  Future<void> put(String key, CachedEntry entry);

  /// Removes [key]. Optional; the default does nothing.
  Future<void> remove(String key) async {}

  /// Removes everything. Optional; the default does nothing.
  Future<void> clear() async {}
}

class _MemorySkyCache extends SkyCache {
  _MemorySkyCache();

  final Map<String, CachedEntry> _entries = <String, CachedEntry>{};

  @override
  Future<CachedEntry?> get(String key) async => _entries[key];

  @override
  Future<void> put(String key, CachedEntry entry) async {
    _entries[key] = entry;
  }

  @override
  Future<void> remove(String key) async {
    _entries.remove(key);
  }

  @override
  Future<void> clear() async => _entries.clear();
}

class _NullSkyCache extends SkyCache {
  const _NullSkyCache();

  @override
  Future<CachedEntry?> get(String key) async => null;

  @override
  Future<void> put(String key, CachedEntry entry) async {}
}
