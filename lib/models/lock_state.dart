enum LockState {
  /// Stencil is available for editing by any user.
  available,
  /// Stencil is currently being edited by a user and is locked to others.
  locked,
  /// Stencil has been modified but not yet committed to the canonical model.
  dirty,
  /// Stencil is read-only (e.g., a background reference or during a global save).
  readOnly,
}
