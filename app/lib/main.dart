import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/env.dart';
import 'core/supabase.dart';

/// Everything the app needs before `runApp`; shared by every entry point.
Future<void> bootstrap() async {
  // Plugins (session storage) must be ready before Supabase starts.
  WidgetsFlutterBinding.ensureInitialized();
  Env.ensureValid();
  await initSupabase();
}

Future<void> main() async {
  await bootstrap();

  // ProviderScope holds all Riverpod state.
  runApp(const ProviderScope(child: SportifyApp()));
}
