import 'dart:typed_data';

/// FarmHash is a high-performance non-cryptographic hash function.
/// We use it here to generate stable, unique integer IDs from human-readable strings.
class FarmHash {
  /// Generates a 64-bit hash for a given string.
  /// This is used as a primary key in the SQLite database.
  static int hash64(String input) {
    final bytes = Uint8List.fromList(input.codeUnits);
    int hash = 0;
    for (var b in bytes) {
      hash ^= b;
      hash *= 0x5bd1e995;
      hash ^= hash >>> 15;
    }
    // Make it positive and stable
    return (hash & 0x7FFFFFFFFFFFFFFF).toInt();
  }
}
