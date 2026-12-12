import 'package:sozu_tmt/persistence/database_service.dart';
import 'package:sozu_tmt/persistence/persistence_provider.dart';

PersistenceProvider createPlatformPersistenceProvider() => SQLiteProvider();
