import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportify/app.dart';
import 'package:sportify/dev/phone_insets.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/auth/ui/auth_page.dart';

import '../support/fake_auth_repository.dart';

// The safe areas of an iPhone 18 Pro, measured on the simulator.
const _iphoneInsets = EdgeInsets.only(top: 62, bottom: 34);

void main() {
  setUp(() {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({'intro_seen': true});
  });

  testWidgets('the app sees the iPhone safe areas', (tester) async {
    late MediaQueryData seen;
    await tester.pumpWidget(MaterialApp(
      builder: phoneInsetsBuilder,
      home: Builder(builder: (context) {
        seen = MediaQuery.of(context);
        return const SizedBox();
      }),
    ));

    expect(seen.padding, _iphoneInsets);
    expect(seen.viewPadding, _iphoneInsets);
  });

  testWidgets('everything else still comes from the real window', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300); // an open keyboard
    addTearDown(tester.view.reset);

    late MediaQueryData seen;
    await tester.pumpWidget(MaterialApp(
      builder: phoneInsetsBuilder,
      home: Builder(builder: (context) {
        seen = MediaQuery.of(context);
        return const SizedBox();
      }),
    ));

    expect(seen.size, const Size(402, 874));
    expect(seen.viewInsets.bottom, 300);
  });

  testWidgets('SafeArea keeps content clear of the island and the home indicator', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      builder: phoneInsetsBuilder,
      home: const SafeArea(child: SizedBox.expand(key: Key('content'))),
    ));

    final rect = tester.getRect(find.byKey(const Key('content')));
    expect(rect.top, 62);
    expect(rect.bottom, 874 - 34);
  });

  testWidgets('SportifyApp applies the builder it is given', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        sessionProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: const SportifyApp(builder: phoneInsetsBuilder),
    ));
    await tester.pumpAndSettle(); // the intro flag is read first

    final context = tester.element(find.byType(AuthPage));
    expect(MediaQuery.paddingOf(context).top, 62);
  });

  testWidgets('without a builder the real window is used (Android and iOS builds)', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        sessionProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: const SportifyApp(),
    ));
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(AuthPage));
    expect(MediaQuery.paddingOf(context), EdgeInsets.zero);
  });
}
