import 'package:flutter/foundation.dart';

/// Build-time configuration.
///
/// Values come from `--dart-define-from-file=env/<name>.json` (see
/// `env/example.json`), so no URL or key is hard-coded and each environment
/// is a different file, not a code change.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Optional. Without it nothing is reported anywhere (see docs/monitoring.md).
  static const sentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const sentryEnvironment = String.fromEnvironment('SENTRY_ENVIRONMENT', defaultValue: 'development');

  /// Fails at startup instead of later with a confusing network error.
  static void ensureValid() =>
      check(url: supabaseUrl, publishableKey: supabasePublishableKey, isRelease: kReleaseMode);

  @visibleForTesting
  static void check({required String url, required String publishableKey, required bool isRelease}) {
    final missing = [
      if (url.isEmpty) 'SUPABASE_URL',
      if (publishableKey.isEmpty) 'SUPABASE_PUBLISHABLE_KEY',
    ];
    if (missing.isNotEmpty) {
      throw StateError(
        'Missing build config: ${missing.join(', ')}. '
        'Run with --dart-define-from-file=env/dev.json (copy env/example.json).',
      );
    }

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw StateError('SUPABASE_URL is not a valid URL: $url');
    }
    // A store build must never ship pointing at a laptop or over plain HTTP.
    if (isRelease && uri.scheme != 'https') {
      throw StateError('Release builds need an https SUPABASE_URL, got: $url');
    }
  }
}
