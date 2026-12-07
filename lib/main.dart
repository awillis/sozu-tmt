import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:sozu_tmt/persistence/persistence_manager.dart';
import 'package:sozu_tmt/persistence/web_lite_provider.dart';

void main() {
  if (kIsWeb) {
    PersistenceManager.initialize(WebLiteProvider());
  }
  runApp(const SozuTmtApp());
}

class SozuTmtApp extends StatelessWidget {
  const SozuTmtApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sozu TMT Open',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const Scaffold(
        appBar: AppBar(title: Text('Sozu TMT Open')),
        body: Center(child: Text('Welcome to the TMT Open Audit Tool')),
      ),
    );
  }
}