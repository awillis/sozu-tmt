import 'package:sozu_tmt/services/validation_engine.dart';
import 'package:sozu_tmt/services/validation_engine_desktop.dart';

ValidationEngine createPlatformValidationEngine() => DesktopValidationEngine();
