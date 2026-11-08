import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'env.dart';

/// Call once in `main()` before `runApp`.
Future<void> initSupabase() => Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabasePublishableKey,
    );

/// The single Supabase client. Repositories read it from here instead of
/// `Supabase.instance`, so tests can override it with a fake.
final supabaseClientProvider = Provider<SupabaseClient>((ref) => Supabase.instance.client);
