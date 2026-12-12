import 'dart:convert';

/// Deterministic non-cryptographic hash function safe across Dart VM and Web (JS).
/// Produces a positive 31-bit integer suitable for SQLite and Web storage keys.
class FarmHash {
  static int hash64(String input) {
    final bytes = utf8.encode(input);
    var hash = 0x811c9dc5; // FNV-1a 32-bit offset basis
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }
}
