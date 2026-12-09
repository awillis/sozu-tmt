import 'package:sozu_tmt/models/sozu_model.dart';

/// A desktop implementation of the validation engine using Isolates.
/// TODO: Implement actual Isolate-based validation.
class DesktopValidationEngine implements ValidationEngine {
  @override
  Future<List<String>> validate(Diagram diagram) async {
    // TODO: Offload to Isolate
    return []; // Placeholder
  }
}
