import 'package:sozu_tmt/models/sozu_model.dart';
import 'dart:html' as html;
import 'dart:convert';

/// A web implementation of the validation engine using Web Workers.
class WebValidationEngine implements ValidationEngine {
  late html.Worker _worker;

  WebValidationEngine() {
    // In a real app, we'd use a more robust way to load the worker script.
    _worker = html.Worker('workers/validation_worker.js');
  }

  @override
  Future<List<String>> validate(Diagram diagram) async {
    final completer = Completer<List<String>>();
    
    _worker.postMessage(jsonEncode(diagram.toJson()));
    
    _worker.onmessage.listen((event) {
      final data = jsonDecode(event.data as String);
      if (data['success'] == true) {
        completer.complete(List<String>.from(data['errors']));
      } else {
        completer.complete(['Unknown error occurred in validation worker.']);
      }
    });

    return completer.future;
  }
}
