import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/rego_evaluator.dart';

/// Message protocol for communication between the main isolate and the
/// validation worker isolate.
enum IsolateMessageType {
  validate,
  result,
}

class IsolateMessage {
  final IsolateMessageType type;
  final String? diagramJson;

  const IsolateMessage({
    required this.type,
    this.diagramJson,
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

  /// The Isolate name used when spawning the validation worker.
  static const String _isolateName = 'sozu_validation';

  /// Spawns the background Isolate if it hasn't been spawned yet.
  void _ensureIsolate() {
    if (_validationIsolate != null) return;

    _receivePort = ReceivePort();
    _messageController = StreamController<IsolateMessage>.broadcast();

    _validationIsolate = Isolate.spawn<IsolateMessage>(
      _validationWorker,
      _receivePort!.sendPort,
      name: _isolateName,
    );

    _receivePort!.listen((message) {
      _messageController.add(message);
    });
  }

  @override
  Future<List<String>> validate(Diagram diagram) async {
    _ensureIsolate();

    if (_validationIsolate == null) {
      // Fallback: run synchronously if isolate failed to spawn.
      return _evaluator.evaluate(diagram);
    }

    // Serialize the diagram to JSON and send to the isolate.
    final port = _receivePort!.sendPort;
    port.send(IsolateMessage(
      type: IsolateMessageType.validate,
      diagramJson: jsonEncode(diagram),
    ));

    // Wait for the result.
    final result = await _messageController.stream
        .where((msg) => msg.type == IsolateMessageType.result)
        .first;

    return result.diagramJson ?? const [];
  }

  /// The worker function running on the background Isolate.
  /// Returns a SendPort for the isolate to communicate back.
  SendPort _validationWorker(SendPort sendPort) {
    final port = ReceivePort();

    port.listen((message) async {
      if (message.type != IsolateMessageType.validate) return;

      if (message.diagramJson == null) return;

      // Deserialize the diagram on the isolate.
      final diagram = Diagram.fromJson(jsonDecode(message.diagramJson!));
      final errors = await _evaluator.evaluate(diagram);

      sendPort.send(IsolateMessage(
        type: IsolateMessageType.result,
        diagramJson: jsonEncode(errors),
      ));
    });

    return port.sendPort;
  }

  /// Closes the isolate and cleans up resources.
  void dispose() {
    _validationIsolate?.kill(priority: Isolate.immediate);
    _receivePort?.close();
    _messageController.close();
    _validationIsolate = null;
    _receivePort = null;
  }
}
