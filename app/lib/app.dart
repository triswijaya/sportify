import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'features/auth/ui/auth_gate.dart';

class SportifyApp extends StatelessWidget {
  const SportifyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sportify',
      theme: buildTheme(),
      home: const AuthGate(),
    );
  }
}
