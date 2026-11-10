// Entry point for developing in Chrome inside the iPhone frame (app/web/index.html):
//
//   flutter run -d chrome -t lib/main_framed.dart --dart-define-from-file=env/dev.json
//
// Android and iOS builds use main.dart, which never imports this file, so none of
// this code is part of them.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'dev/phone_insets.dart';
import 'main.dart' show bootstrap;

Future<void> main() async {
  await bootstrap();

  // Scrolling, page transitions and text selection as on an iPhone, not as on the web.
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

  runApp(const ProviderScope(child: SportifyApp(builder: phoneInsetsBuilder)));
}
