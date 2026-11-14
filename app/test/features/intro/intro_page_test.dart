import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/auth/ui/auth_gate.dart';
import 'package:sportify/features/auth/ui/auth_page.dart';
import 'package:sportify/features/intro/state/intro_providers.dart';
import 'package:sportify/features/intro/ui/intro_page.dart';

import '../../support/fake_auth_repository.dart';

void main() {
  Future<void> pumpGate(WidgetTester tester, {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(prefs);
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          sessionProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the first launch opens on the intro, not on sign-in', (tester) async {
    await pumpGate(tester);

    expect(find.byType(IntroPage), findsOneWidget);
    expect(find.byType(AuthPage), findsNothing);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('Next moves through the four screens and the last says Get Started', (tester) async {
    await pumpGate(tester);

    expect(find.text('Want to play sports but don’t have anyone to play with?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('intro-next')));
    await tester.pumpAndSettle();
    expect(find.text('Find people to play with!'), findsOneWidget);
    await tester.tap(find.byKey(const Key('intro-next')));
    await tester.pumpAndSettle();
    expect(find.text('Play games without the CHAOS'), findsOneWidget);
    await tester.tap(find.byKey(const Key('intro-next')));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
  });

  testWidgets('swiping works too, and the dots follow', (tester) async {
    await pumpGate(tester);

    double dotWidth(int i) => tester.getSize(find.byKey(Key('intro-dot-$i'))).width;
    // The lit dot is 14 wider than the others.
    expect(dotWidth(0) - dotWidth(1), 14);

    await tester.fling(find.byKey(const Key('intro-pages')), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Find people to play with!'), findsOneWidget);
    expect(dotWidth(1) - dotWidth(0), 14);
  });

  testWidgets('Get Started goes to sign-in, and the intro is not shown again', (tester) async {
    await pumpGate(tester);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('intro-next')));
      await tester.pumpAndSettle();
    }

    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.byType(IntroPage), findsNothing);
    expect((await SharedPreferences.getInstance()).getBool('intro_seen'), isTrue);
  });

  testWidgets('someone who has seen it goes straight to sign-in', (tester) async {
    await pumpGate(tester, prefs: {'intro_seen': true});

    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.byType(IntroPage), findsNothing);
  });

  test('the flag is remembered between launches', () async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(await container.read(introSeenProvider.future), isFalse);

    await container.read(introSeenProvider.notifier).markSeen();

    final again = ProviderContainer();
    addTearDown(again.dispose);
    expect(await again.read(introSeenProvider.future), isTrue);
  });
}
