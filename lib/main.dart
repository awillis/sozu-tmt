import 'package:material_ui/material_ui.dart';
import 'package:sozu_tmt/pages/home_page.dart';
import 'package:sozu_tmt/persistence/persistence_manager.dart';
import 'package:sozu_tmt/persistence/platform_persistence.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  PersistenceManager.initialize(createPlatformPersistenceProvider());
  runApp(const SozuTmtApp());
}

class SozuTmtApp extends StatelessWidget {
  const SozuTmtApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sozu TMT Open',
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}
