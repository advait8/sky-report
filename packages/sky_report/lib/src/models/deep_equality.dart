/// Structural equality for decoded JSON, so models that hold maps and
/// lists can compare by value without pulling in `package:collection`.
library;

/// Whether [a] and [b] are equal, comparing maps and lists by content.
bool deepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !deepEquals(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// A hash consistent with [deepEquals].
int deepHash(Object? value) {
  if (value is Map) {
    // Order-independent, as map equality above is.
    var hash = 0;
    for (final entry in value.entries) {
      hash ^= Object.hash(entry.key, deepHash(entry.value));
    }
    return Object.hash(value.length, hash);
  }
  if (value is List) return Object.hashAll(value.map(deepHash));
  return value.hashCode;
}
