import 'dart:convert';
import 'package:sozu_tmt/models/sozu_model.dart';
import 'package:sozu_tmt/services/sozu_core_bridge_stub.dart'
    if (dart.library.ffi) 'package:sozu_tmt/services/sozu_core_bridge_native.dart'
    if (dart.library.js_interop) 'package:sozu_tmt/services/sozu_core_bridge_web.dart';

/// Structured Rego policy violation returned by `sozu-core`.
class PolicyViolation {
  final String ruleId;
  final String packageName;
  final String? diagramId;
  final String? entityId;
  final String severity;
  final String message;

  const PolicyViolation({
    required this.ruleId,
    required this.packageName,
    this.diagramId,
    this.entityId,
    required this.severity,
    required this.message,
  });

  factory PolicyViolation.fromJson(Map<String, dynamic> json) {
    return PolicyViolation(
      ruleId: (json['rule_id'] as String?) ?? '',
      packageName: (json['package'] as String?) ?? '',
      diagramId: json['diagram_id'] as String?,
      entityId: json['entity_id'] as String?,
      severity: (json['severity'] as String?) ?? 'error',
      message: (json['message'] as String?) ?? '',
    );
  }
}

/// Structured graph integrity issue returned by `sozu-core`.
class GraphIssue {
  final String code;
  final String? diagramId;
  final String? entityId;
  final String message;

  const GraphIssue({
    required this.code,
    this.diagramId,
    this.entityId,
    required this.message,
  });

  factory GraphIssue.fromJson(Map<String, dynamic> json) {
    return GraphIssue(
      code: (json['code'] as String?) ?? '',
      diagramId: json['diagram_id'] as String?,
      entityId: json['entity_id'] as String?,
      message: (json['message'] as String?) ?? '',
    );
  }
}

/// Platform-neutral bridge to the Rust `sozu-core` facade (`sozu-ffi` / `sozu-wasm`).
abstract class SozuCoreBridge {
  static SozuCoreBridge? _instance;

  /// Lazily initialized platform-specific bridge instance.
  static SozuCoreBridge get instance => _instance ??= createPlatformBridge();

  /// Whether the native shared library (`libsozu_ffi`) or WASM module is loaded.
  bool get isAvailable;

  /// High-Water-Mark merge of two raw 32-bit `DataClassification` vectors.
  int mergeClassification(int a, int b);

  /// Validates structural integrity of a canonical `sozu-core` diagram JSON payload.
  List<GraphIssue> validateDiagramJson(String diagramJson);

  /// Validates DAG + structural integrity of a canonical `sozu-core` model JSON payload.
  List<GraphIssue> validateModelJson(String modelJson);

  /// Evaluates Rego policies against a canonical `sozu-core` diagram JSON payload.
  List<PolicyViolation> evaluateDiagramJson(
    String diagramJson, {
    bool includeBuiltins = true,
    Map<String, String>? extraPolicies,
  });

  /// Convenience wrapper accepting a Flutter [Diagram].
  List<GraphIssue> validateDiagram(Diagram diagram) {
    return validateDiagramJson(jsonEncode(diagram.toCoreJson()));
  }

  /// Convenience wrapper accepting a Flutter [Diagram].
  List<PolicyViolation> evaluateDiagram(
    Diagram diagram, {
    bool includeBuiltins = true,
    Map<String, String>? extraPolicies,
  }) {
    return evaluateDiagramJson(
      jsonEncode(diagram.toCoreJson()),
      includeBuiltins: includeBuiltins,
      extraPolicies: extraPolicies,
    );
  }
}
