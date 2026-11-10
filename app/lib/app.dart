import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'features/auth/ui/auth_gate.dart';

class SportifyApp extends StatelessWidget {
  const SportifyApp({super.key, this.builder});

  /// Wraps every screen. Null on a real device. The Chrome development entry
  /// point uses it to fake the iPhone's safe areas (see `main_framed.dart`).
  final TransitionBuilder? builder;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sportify',
      theme: buildTheme(),
      builder: builder,
      home: const AuthGate(),
    );
  }
}
