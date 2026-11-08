import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  // ProviderScope tempat semua state Riverpod disimpan.
  runApp(const ProviderScope(child: SportifyApp()));
}
