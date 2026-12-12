import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';
import 'package:sozu_tmt/services/platform_validation_engine.dart';
import 'package:sozu_tmt/services/validation_engine.dart';

/// Types of changes that can occur in the diagram.
enum ChangeType {
  stencilMoved,
  stencilAdded,
  stencilUpdated,
  flowAdded,
  flowUpdated,
  boundaryAdded,
  boundaryUpdated,
}

/// Represents a change event in the diagram that triggers a validation request.
class ModelChangeEvent {
  final ChangeType type;
  final String id;
  final dynamic data;

  const ModelChangeEvent({
    required this.type,
    required this.id,
    this.data,
  });
}

/// Manages the sequential FIFO queue of validation requests and coordinates
/// background policy evaluation and mentor feedback emission.
class ValidationDispatcher {
  final ValidationEngine engine;
  final FeedbackManager _feedbackManager;

  final StreamController<List<String>> _resultsController =
      StreamController<List<String>>.broadcast();

  final StreamController<List<MentorMessage>> _mentorResultsController =
      StreamController<List<MentorMessage>>.broadcast();

  /// Stream of raw policy validation errors.
  Stream<List<String>> get results => _resultsController.stream;

  /// Stream of human-friendly mentor feedback messages.
  Stream<List<MentorMessage>> get mentorResults =>
      _mentorResultsController.stream;

  final List<Future<void> Function()> _pendingTasks = [];
  bool _isProcessing = false;
  bool _isDisposed = false;

  ValidationDispatcher({
    ValidationEngine? engine,
    FeedbackManager? feedbackManager,
  })  : engine = engine ?? createPlatformValidationEngine(),
        _feedbackManager = feedbackManager ?? FeedbackManager();

  /// Submits a change event for validation and ensures sequential FIFO processing.
  Future<void> dispatch(ModelChangeEvent event, Diagram diagram) async {
    if (_isDisposed) return;

    final completer = Completer<void>();

    _pendingTasks.add(() async {
      try {
        if (_isDisposed) return;
        final rawErrors = await engine.validate(diagram);
        if (_isDisposed) return;

        if (!_resultsController.isClosed) {
          _resultsController.add(rawErrors);
        }
        if (!_mentorResultsController.isClosed) {
          _mentorResultsController
              .add(_feedbackManager.getMentorMessages(rawErrors));
        }
      } catch (e, stack) {
        debugPrint('Validation task failed: $e\n$stack');
      } finally {
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    });

    if (!_isProcessing) {
      unawaited(_processNext());
    }

    return completer.future;
  }

  /// Processes queued validation tasks sequentially in FIFO order.
  Future<void> _processNext() async {
    if (_isProcessing) return;
    _isProcessing = true;

    try {
      while (_pendingTasks.isNotEmpty && !_isDisposed) {
        final task = _pendingTasks.removeAt(0);
        await task();
      }
    } finally {
      _isProcessing = false;
    }
  }

  /// Clears currently emitted results.
  void clear() {
    if (_isDisposed) return;
    if (!_resultsController.isClosed) {
      _resultsController.add(const []);
    }
    if (!_mentorResultsController.isClosed) {
      _mentorResultsController.add(const []);
    }
  }

  /// Disposes of engine resources and closes result streams.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _pendingTasks.clear();
    _resultsController.close();
    _mentorResultsController.close();
    engine.dispose();
  }
}
