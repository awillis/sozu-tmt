import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'package:sozu_tmt/models/data_classification.dart';
import 'package:sozu_tmt/services/sozu_core_bridge.dart';

/// WebAssembly bridge delegating to `globalThis.sozuWasm` (loaded from `crates/sozu-wasm`).
class WebSozuCoreBridge extends SozuCoreBridge {
  JSObject? get _wasm {
    final prop = globalContext.getProperty('sozuWasm'.toJS);
    if (prop.isUndefinedOrNull) return null;
    return prop as JSObject;
  }

  @override
  bool get isAvailable => _wasm != null;

  @override
  int mergeClassification(int a, int b) {
    final wasm = _wasm;
    if (wasm != null) {
      final res = wasm.callMethod<JSNumber>(
        'merge_classification'.toJS,
        a.toJS,
        b.toJS,
      );
      return res.toDartInt;
    }
    return DataClassification(a).merge(DataClassification(b)).value;
  }

  @override
  List<GraphIssue> validateDiagramJson(String diagramJson) {
    final wasm = _wasm;
    if (wasm == null) return const [];
    final raw = wasm
        .callMethod<JSString>('validate_diagram_json'.toJS, diagramJson.toJS)
        .toDart;
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => GraphIssue.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  List<GraphIssue> validateModelJson(String modelJson) {
    final wasm = _wasm;
    if (wasm == null) return const [];
    final raw = wasm
        .callMethod<JSString>('validate_model_json'.toJS, modelJson.toJS)
        .toDart;
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => GraphIssue.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  List<PolicyViolation> evaluateDiagramJson(
    String diagramJson, {
    bool includeBuiltins = true,
    Map<String, String>? extraPolicies,
  }) {
    final wasm = _wasm;
    if (wasm == null) return const [];
    final extra = (extraPolicies != null && extraPolicies.isNotEmpty)
        ? jsonEncode(extraPolicies).toJS
        : null;
    final raw = wasm
        .callMethod<JSString>(
          'evaluate_diagram_json'.toJS,
          diagramJson.toJS,
          includeBuiltins.toJS,
          extra,
        )
        .toDart;
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) =>
            PolicyViolation.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}

SozuCoreBridge createPlatformBridge() => WebSozuCoreBridge();
