import 'package:flutter/material.dart';

import 'screens/workspace_shell.dart';
import 'theme/studio_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QtClassApp());
}

class QtClassApp extends StatelessWidget {
  const QtClassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '量潮课堂',
      debugShowCheckedModeBanner: false,
      theme: buildStudioTheme(),
      home: const WorkspaceShell(),
    );
  }
}
