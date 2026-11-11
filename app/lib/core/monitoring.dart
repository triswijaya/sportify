import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'env.dart';

/// Runs the app with crash and error reporting to Sentry when a DSN is configured, and without any
/// reporting when it is not (as on a laptop). [startMonitoring] is replaceable for tests.
Future<void> runWithMonitoring({
  required String dsn,
  required Future<void> Function() run,
  Future<void> Function(String dsn, Future<void> Function() run) startMonitoring = _startSentry,
}) {
  if (dsn.trim().isEmpty) return run();
  return startMonitoring(dsn.trim(), run);
}

Future<void> _startSentry(String dsn, Future<void> Function() run) => SentryFlutter.init((options) {
  options.dsn = dsn;
  options.environment = Env.sentryEnvironment;
  // Errors are always sent. A tenth of sessions also report timings (start up, slow and frozen frames).
  options.tracesSampleRate = 0.1;
  // No IP address, no cookies, no user details; no screenshots of what people wrote.
  options.sendDefaultPii = false;
  options.attachScreenshot = false;
  // Not worth reporting while developing on a laptop.
  options.debug = kDebugMode;
}, appRunner: run);
