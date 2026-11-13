import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';

void main() {
  test('Apple platforms use the system font, the rest use Inter', () {
    expect(fontFamilyFor(TargetPlatform.iOS), isNull);
    expect(fontFamilyFor(TargetPlatform.macOS), isNull);
    expect(fontFamilyFor(TargetPlatform.android), 'Inter');
    expect(fontFamilyFor(TargetPlatform.linux), 'Inter');
  });

  test('the theme asks for Inter on Android', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(buildTheme().textTheme.bodyMedium?.fontFamily, 'Inter');
  });

  test('the font file and its licence are in the project, and the font is declared', () {
    // A missing file would only show up as the wrong font on a phone, so check it here.
    expect(File('assets/fonts/Inter.ttf').existsSync(), isTrue);
    expect(File('assets/fonts/OFL.txt').readAsStringSync(), contains('SIL Open Font License'));
    expect(File('pubspec.yaml').readAsStringSync(), contains('asset: assets/fonts/Inter.ttf'));
  });
}
