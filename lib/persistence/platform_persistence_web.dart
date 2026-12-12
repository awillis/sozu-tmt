import 'package:sozu_tmt/persistence/persistence_provider.dart';
import 'package:sozu_tmt/persistence/web_lite_provider.dart';

PersistenceProvider createPlatformPersistenceProvider() => WebLiteProvider();
