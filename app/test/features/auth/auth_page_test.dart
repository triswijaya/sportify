import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/ui/auth_page.dart';

import '../../support/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repo;

  setUp(() => repo = FakeAuthRepository());

  Future<void> pumpPage(WidgetTester tester) => tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: AuthPage()),
        ),
      );

  Future<void> fill(WidgetTester tester, {String email = 'tris@sportify.test', String password = 'secret1'}) async {
    await tester.enterText(find.byKey(const Key('email')), email);
    await tester.enterText(find.byKey(const Key('password')), password);
  }

  final submit = find.byKey(const Key('submit'));

  testWidgets('starts in sign-in mode', (tester) async {
    await pumpPage(tester);
    expect(find.descendant(of: submit, matching: find.text('Masuk')), findsOneWidget);
  });

  testWidgets('empty fields show messages and call nothing', (tester) async {
    await pumpPage(tester);
    await tester.tap(submit);
    await tester.pump();

    expect(find.text('Isi email yang valid'), findsOneWidget);
    expect(find.text('Password minimal 6 karakter'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('a malformed email is rejected before any request', (tester) async {
    await pumpPage(tester);
    await fill(tester, email: 'not-an-email');
    await tester.tap(submit);
    await tester.pump();

    expect(find.text('Isi email yang valid'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('signs in with the trimmed email', (tester) async {
    await pumpPage(tester);
    await fill(tester, email: '  tris@sportify.test  ');
    await tester.tap(submit);
    await tester.pump();

    expect(repo.calls, ['signIn tris@sportify.test']);
  });

  testWidgets('shows the message of a failed sign-in', (tester) async {
    repo.error = const AuthFailure('Email atau password salah.');
    await pumpPage(tester);
    await fill(tester);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.text('Email atau password salah.'), findsOneWidget);
  });

  testWidgets('the button is disabled while a request is running', (tester) async {
    repo.hold = Completer<void>();
    await pumpPage(tester);
    await fill(tester);
    await tester.tap(submit);
    await tester.pump();

    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    repo.hold!.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
  });

  testWidgets('the toggle switches to sign-up and signs up', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const Key('toggle-mode')));
    await tester.pump();
    expect(find.descendant(of: submit, matching: find.text('Daftar')), findsOneWidget);

    await fill(tester);
    await tester.tap(submit);
    await tester.pump();
    expect(repo.calls, ['signUp tris@sportify.test']);
  });

  testWidgets('tells the user to check their email when confirmation is required', (tester) async {
    repo.signUpStartsSession = false;
    await pumpPage(tester);
    await tester.tap(find.byKey(const Key('toggle-mode')));
    await tester.pump();
    await fill(tester);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.textContaining('email'), findsWidgets);
    expect(find.byKey(const Key('info')), findsOneWidget);
  });

  testWidgets('switching mode clears an old error', (tester) async {
    repo.error = const AuthFailure('Email atau password salah.');
    await pumpPage(tester);
    await fill(tester);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Email atau password salah.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('toggle-mode')));
    await tester.pump();
    expect(find.text('Email atau password salah.'), findsNothing);
  });
}
