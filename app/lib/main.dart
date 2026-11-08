import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/env.dart';
import 'core/supabase.dart';

Future<void> main() async {
  // Plugins (session storage) must be ready before Supabase starts.
  WidgetsFlutterBinding.ensureInitialized();
  Env.ensureValid();
  await initSupabase();

  // ProviderScope tempat semua state Riverpod disimpan.
  runApp(const ProviderScope(child: SportifyApp()));
}
