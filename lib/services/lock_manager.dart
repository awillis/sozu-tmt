import 'package:sozu_tmt/models/lock_state.dart';

/// Manages locking states for stencils in a diagram.
class LockManager {
  /// Singleton instance.
  static final LockManager _instance = LockManager._internal();
  factory LockManager() => _instance;

  LockManager._internal();

  /// Maps stencil IDs to their current lock state.
  final Map<String, LockState> _locks = {};

  /// Acquires a lock for a specific stencil.
  /// Returns true if the lock was successfully acquired.
  bool acquireLock(String stencilId) {
    if (getLockState(stencilId) == LockState.available) {
      _locks[stencilId] = LockState.locked;
      return true;
    }
    return false;
  }

  /// Releases a lock for a specific stencil.
  void releaseLock(String stencilId) {
    if (_locks[stencilId] == LockState.locked) {
      _locks[stencilId] = LockState.available;
    }
  }

  /// Gets the current lock state for a specific stencil.
  /// Returns [LockState.available] if the stencil is not locked or doesn't exist.
  LockState getLockState(String stencilId) {
    return _locks[stencilId] ?? LockState.available;
  }

  /// Returns all currently locked stencil IDs.
  List<String> get lockedStencilIds => _locks.entries
      .where((e) => e.value == LockState.locked)
      .map((e) => e.key)
      .toList();

  /// Clears all locks.
  void clearAllLocks() {
    _locks.clear();
  }
}
