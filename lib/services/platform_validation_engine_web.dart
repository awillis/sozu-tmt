import 'package:sozu_tmt/services/validation_engine.dart';
import 'package:sozu_tmt/services/validation_engine_web.dart';

ValidationEngine createPlatformValidationEngine() => WebValidationEngine();
