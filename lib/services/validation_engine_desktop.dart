import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/rego_evaluator.dart';
import 'package:sozu_tmt/services/feedback_manager.dart';

/// Message protocol for communication between the main isolate and the
/// validation worker isolate.
enum IsolateMessageType {
  validate,
  result,
}

class IsolateMessage {
  final IsolateMessageType type;
  final String? diagramJson;
  final String? errorMessage;

  const IsolateMessage({
    required this.type,
    this.diagramJson,
    this.errorMessage,
  });
}

/// A desktop implementation of the validation engine using Isolates.
/// Spawns a background Isolate for validation to keep the UI responsive.
class DesktopValidationEngine implements ValidationEngine {
  final RegoEvaluator _evaluator = RegoEvaluator();
  Isolate? _validationIsolate;
  ReceivePort? _receivePort;
  StreamController<IsolateMessage> _messageController =
      StreamController<IsolateMessage>.broadcast();

  /// Spawns a background Isolate for validation.
  Future<void> _ensureIsolate() async {
    if (_validationIsolate != null) return;

    _receivePort = ReceivePort();
    _validationIsolate = await Isolate.spawn(
      _validationEntry,
      {'port': _receivePort!.sendPort, 'diagram': _evaluator.evaluate_dummy_input()}, // Dummy for now
    );

    _receivePort?.listen((message) {
      if (message is IsolateMessage && message.type == IsolateMessageType.result) {
        _messageController.add(message);
      }
    });
  }

  /// Placeholder for isolate entry point.
  /// In a real implementation, this would be a top-level function or a static method.
  static void _validationEntry(SendPort sendPort) {
    // Logic to be implemented to perform validation off-thread.
  }

  @override
  Future<List<String>> validate(Diagram diagram) async {
    _ensureIsolate();

    if (_validationIsolate == null) {
      // Fallback: run synchronously if isolate failed to initialize.
      return await _evaluator.evaluate(diagram);
    }

    final completer = Completer<List<String>>();

    _messageController.stream.listen((message) {
      if (message.type == IsolateMessageType.result) {
        completer.complete(message.errorMessage != null ? [message.errorMessage!] : []);
      }
    });

    _messageController.add(IsolateMessage(
      type: IsolateMessageType.validate,
      diagramJson: jsonEncode(diagram.toJson()),
    ));

    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => _evaluator.evaluate(diagram),
    );
  }

  @override
  Future<List<MentorMessage>> validateWithFeedback(Diagram diagram) async {
    final rawErrors = await validate(diagram);
    final feedbackManager = FeedbackManager();
    return feedbackManager.getMentorMessages(rawErrors);
  }

  @override
  void dispose() {
    _validationIsolate?.kill();
    _messageController.close();
  }
}
