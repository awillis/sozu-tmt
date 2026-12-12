import 'package:sozu_tmt/models/data_classification.dart';
import 'package:sozu_tmt/services/sozu_core_bridge.dart';

/// Fallback stub bridge used when neither `dart:ffi` nor `dart:js_interop` is available.
class StubSozuCoreBridge extends SozuCoreBridge {
  @override
  bool get isAvailable => false;

  @override
  int mergeClassification(int a, int b) {
    return DataClassification(a).merge(DataClassification(b)).value;
  }

  @override
  List<GraphIssue> validateDiagramJson(String diagramJson) => const [];

  @override
  List<GraphIssue> validateModelJson(String modelJson) => const [];

  @override
  List<PolicyViolation> evaluateDiagramJson(
    String diagramJson, {
    bool includeBuiltins = true,
    Map<String, String>? extraPolicies,
  }) =>
      const [];
}

SozuCoreBridge createPlatformBridge() => StubSozuCoreBridge();
