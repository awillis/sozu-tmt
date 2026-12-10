import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/validation_engine.dart';
import 'package:sozu_tmt/services/validation_engine_desktop.dart';
import 'package:sozu_tmt/services/validation_engine_web.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';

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

/// Manages the queue of validation requests and coordinates the validation pipeline.
/// In Phase 3, validation is offloaded to a background engine (Web Worker or Isolate).
class ValidationDispatcher {
  /// The engine used for validation.
  final ValidationEngine engine;

  /// A stream of validation results.
  /// Each result contains the list of error messages for the current diagram state.
  final StreamController<List<String>> _resultsController =
      StreamController<List<String>>.broadcast();

  /// A stream of mentored feedback.
  /// This stream provides human-friendly guidance based on the validation results.
  final StreamController<List<MentorMessage>> _mentorResultsController =
      StreamController<List<MentorMessage>>.broadcast();

  /// A stream that listeners (like the PolicyOverlay) can subscribe to.
  Stream<List<String>> get results => _resultsController.stream;

  /// A stream that listeners (like the UI) can subscribe to for mentored feedback.
  Stream<List<MentorMessage>> get mentorResults => _mentorResultsController.stream;

  /// The current diagram being validated.
  Diagram? _currentDiagram;

  /// Internal queue of validation tasks (FIFO).
  final List<Future<void> Function()> _pendingTasks = [];

  /// Tracks if a validation task is currently being processed.
  bool _isProcessing = false;

  /// Submits a change event for validation and ensures sequential processing.
  /// In Phase 3, this dispatches to a background engine (Web Worker or Isolate).
  Future<void> dispatch(ModelChangeEvent event, Diagram diagram) async {
    _currentDiagram = diagram;

    _pendingTasks.add(() async {
      final rawErrors = await engine.validate(diagram);
      _resultsController.add(rawErrors);
      
      // Also provide mentored feedback.
      final feedbackManager = FeedbackManager();
      _mentorResultsController.add(feedbackManager.getMentorMessages(rawErrors));
    });

    if (!_isProcessing) {
      _processNext();
    }
  }

  /// Processes the next task in the queue (FIFO order).
  Future<void> _processNext() async {
    if (_pendingTasks.isEmpty) {
      _isProcessing = false;
      return;
    }

    _isProcessing = true;
    final task = _pendingTasks.removeAt(0);
    await task();
    _processNext();
  }

  /// Clears the results.
  void clear() {
    _resultsController.add([]);
    _mentorResultsController.add([]);
  }

  /// Disposes of engine resources and closes the results stream.
  void dispose() {
    _isProcessing = false;
    _resultsController.close();
    _mentorResultsController.close();
    engine.dispose();
  }

  /// Factory constructor to initialize with the correct engine for the platform.
  factory ValidationDispatcher({ValidationEngine? engine}) : this(
        engine: engine ?? (kIsWeb ? WebValidationEngine() : DesktopValidationEngine()),
      );
}