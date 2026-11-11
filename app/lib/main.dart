import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/env.dart';
import 'core/monitoring.dart';
import 'core/supabase.dart';
import 'features/push/data/firebase_push_service.dart';
import 'features/push/data/push_service.dart';

/// Everything the app needs before `runApp`; shared by every entry point.
Future<void> bootstrap() async {
  // Plugins (session storage) must be ready before Supabase starts.
  WidgetsFlutterBinding.ensureInitialized();
  Env.ensureValid();
  await initSupabase();
}

Future<void> main() => runWithMonitoring(dsn: Env.sentryDsn, run: _start);

Future<void> _start() async {
  await bootstrap();

  // Notifications work only where Firebase is set up; elsewhere this is a service that does nothing.
  final push = await FirebasePushService.create();

  // ProviderScope holds all Riverpod state.
  runApp(ProviderScope(overrides: [pushServiceProvider.overrideWithValue(push)], child: const SportifyApp()));
}
