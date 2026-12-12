import 'dart:convert';
import 'dart:ffi';
import 'dart:io' show Platform;
import 'package:ffi/ffi.dart';
import 'package:sozu_tmt/models/data_classification.dart';
import 'package:sozu_tmt/services/sozu_core_bridge.dart';

final class _SozuStringResult extends Struct {
  external Pointer<Utf8> data;
  external Pointer<Utf8> error;
}

typedef _MergeClassificationNative = Uint32 Function(Uint32, Uint32);
typedef _MergeClassificationDart = int Function(int, int);

typedef _SingleJsonNative = _SozuStringResult Function(Pointer<Utf8>);
typedef _SingleJsonDart = _SozuStringResult Function(Pointer<Utf8>);

typedef _EvaluateDiagramNative = _SozuStringResult Function(
  Pointer<Utf8>,
  Bool,
  Pointer<Utf8>,
);
typedef _EvaluateDiagramDart = _SozuStringResult Function(
  Pointer<Utf8>,
  bool,
  Pointer<Utf8>,
);

typedef _FreeStringResultNative = Void Function(_SozuStringResult);
typedef _FreeStringResultDart = void Function(_SozuStringResult);

/// Native desktop/mobile FFI bridge backed by `libsozu_ffi` (`crates/sozu-ffi`).
class NativeSozuCoreBridge extends SozuCoreBridge {
  DynamicLibrary? _lib;
  _MergeClassificationDart? _mergeClassification;
  _SingleJsonDart? _validateDiagram;
  _SingleJsonDart? _validateModel;
  _EvaluateDiagramDart? _evaluateDiagram;
  _FreeStringResultDart? _freeStringResult;

  NativeSozuCoreBridge({String? libraryPath}) {
    _lib = _openLibrary(libraryPath);
    final lib = _lib;
    if (lib == null) return;

    _mergeClassification = lib
        .lookupFunction<_MergeClassificationNative, _MergeClassificationDart>(
            'sozu_merge_classification');
    _validateDiagram =
        lib.lookupFunction<_SingleJsonNative, _SingleJsonDart>(
            'sozu_validate_diagram_json');
    _validateModel = lib.lookupFunction<_SingleJsonNative, _SingleJsonDart>(
        'sozu_validate_model_json');
    _evaluateDiagram =
        lib.lookupFunction<_EvaluateDiagramNative, _EvaluateDiagramDart>(
            'sozu_evaluate_diagram_json');
    _freeStringResult =
        lib.lookupFunction<_FreeStringResultNative, _FreeStringResultDart>(
            'sozu_string_result_free');
  }

  static DynamicLibrary? _openLibrary(String? explicitPath) {
    final candidates = <String>[
      if (explicitPath != null && explicitPath.isNotEmpty) explicitPath,
      ..._defaultLibraryNames(),
    ];

    for (final path in candidates) {
      try {
        return DynamicLibrary.open(path);
      } catch (_) {
        // Try next candidate path.
      }
    }
    return null;
  }

  static List<String> _defaultLibraryNames() {
    if (Platform.isLinux) {
      return const [
        'libsozu_ffi.so',
        '../sozu-core/target/release/libsozu_ffi.so',
        '../sozu-core/target/debug/libsozu_ffi.so',
      ];
    }
    if (Platform.isMacOS) {
      return const [
        'libsozu_ffi.dylib',
        '../sozu-core/target/release/libsozu_ffi.dylib',
        '../sozu-core/target/debug/libsozu_ffi.dylib',
      ];
    }
    if (Platform.isWindows) {
      return const [
        'sozu_ffi.dll',
        '../sozu-core/target/release/sozu_ffi.dll',
        '../sozu-core/target/debug/sozu_ffi.dll',
      ];
    }
    return const [];
  }

  @override
  bool get isAvailable => _lib != null;

  @override
  int mergeClassification(int a, int b) {
    final fn = _mergeClassification;
    if (fn != null) return fn(a, b);
    return DataClassification(a).merge(DataClassification(b)).value;
  }

  @override
  List<GraphIssue> validateDiagramJson(String diagramJson) {
    final fn = _validateDiagram;
    if (fn == null) return const [];

    final ptr = diagramJson.toNativeUtf8();
    try {
      final raw = _consumeResult(fn(ptr));
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => GraphIssue.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } finally {
      calloc.free(ptr);
    }
  }

  @override
  List<GraphIssue> validateModelJson(String modelJson) {
    final fn = _validateModel;
    if (fn == null) return const [];

    final ptr = modelJson.toNativeUtf8();
    try {
      final raw = _consumeResult(fn(ptr));
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => GraphIssue.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } finally {
      calloc.free(ptr);
    }
  }

  @override
  List<PolicyViolation> evaluateDiagramJson(
    String diagramJson, {
    bool includeBuiltins = true,
    Map<String, String>? extraPolicies,
  }) {
    final fn = _evaluateDiagram;
    if (fn == null) return const [];

    final diagramPtr = diagramJson.toNativeUtf8();
    final Pointer<Utf8> extraPtr =
        (extraPolicies != null && extraPolicies.isNotEmpty)
            ? jsonEncode(extraPolicies).toNativeUtf8()
            : nullptr;
    try {
      final raw = _consumeResult(fn(diagramPtr, includeBuiltins, extraPtr));
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) =>
              PolicyViolation.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } finally {
      calloc.free(diagramPtr);
      if (extraPtr != nullptr) {
        calloc.free(extraPtr);
      }
    }
  }

  String _consumeResult(_SozuStringResult result) {
    try {
      if (result.error != nullptr) {
        throw StateError('sozu-ffi error: ${result.error.toDartString()}');
      }
      if (result.data == nullptr) return '[]';
      return result.data.toDartString();
    } finally {
      _freeStringResult?.call(result);
    }
  }
}

SozuCoreBridge createPlatformBridge() => NativeSozuCoreBridge();
