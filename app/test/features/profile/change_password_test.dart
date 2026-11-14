import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/profile/data/account_repository.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';
import 'package:sportify/features/profile/ui/profile_tab.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/fake_account_repository.dart';
import '../../support/fake_auth_repository.dart';
import '../../support/fake_profile_repository.dart';

final _session = Session(
  accessToken: 'token',
  tokenType: 'bearer',
  user: const User(
    id: 'user-1',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-11-09T00:00:00Z',
  ),
);

void main() {
  late FakeAuthRepository auth;

  Future<void> openDialog(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          accountRepositoryProvider.overrideWithValue(FakeAccountRepository()),
          profileRepositoryProvider.overrideWithValue(
            FakeProfileRepository(
              profile: const Profile(id: 'user-1', username: 'tris', displayName: 'Tris'),
            ),
          ),
          sessionProvider.overrideWith((ref) => Stream.value(_session)),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: ProfileTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-password')));
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, String first, String second) async {
    await tester.enterText(find.byKey(const Key('password-new')), first);
    await tester.enterText(find.byKey(const Key('password-repeat')), second);
  }

  setUp(() => auth = FakeAuthRepository());

  testWidgets('the settings sheet offers it and the dialog opens empty', (tester) async {
    await openDialog(tester);

    expect(find.text('Change password'), findsWidgets);
    expect(find.byKey(const Key('password-new')), findsOneWidget);
    expect(find.byKey(const Key('password-repeat')), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('a short password is refused before any request', (tester) async {
    await openDialog(tester);
    await fill(tester, '12345', '12345');
    await tester.tap(find.byKey(const Key('password-save')));
    await tester.pump();

    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('two different passwords are refused before any request', (tester) async {
    await openDialog(tester);
    await fill(tester, 'abcdef', 'abcdeg');
    await tester.tap(find.byKey(const Key('password-save')));
    await tester.pump();

    expect(find.text('The two passwords are not the same'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('a good pair is sent once, the dialog closes and a notice says so', (tester) async {
    await openDialog(tester);
    await fill(tester, 'abcdef', 'abcdef');
    await tester.tap(find.byKey(const Key('password-save')));
    await tester.pumpAndSettle();

    expect(auth.calls, ['changePassword abcdef']);
    expect(find.byKey(const Key('password-new')), findsNothing);
    expect(find.text('Password changed.'), findsOneWidget);
  });

  testWidgets('a refusal from the server stays in the dialog with its message', (tester) async {
    auth.error = const AuthFailure('Choose a password different from your current one.');
    await openDialog(tester);
    await fill(tester, 'abcdef', 'abcdef');
    await tester.tap(find.byKey(const Key('password-save')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('password-error')), findsOneWidget);
    expect(find.text('Choose a password different from your current one.'), findsOneWidget);
    expect(tester.widget<TextButton>(find.byKey(const Key('password-save'))).onPressed, isNotNull);
  });

  testWidgets('while it works, a second press does nothing and Cancel is off', (tester) async {
    auth.hold = Completer<void>();
    await openDialog(tester);
    await fill(tester, 'abcdef', 'abcdef');
    await tester.tap(find.byKey(const Key('password-save')));
    await tester.pump();

    expect(tester.widget<TextButton>(find.byKey(const Key('password-save'))).onPressed, isNull);
    expect(tester.widget<TextButton>(find.byKey(const Key('password-cancel'))).onPressed, isNull);
    expect(auth.calls, hasLength(1));

    auth.hold!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('Cancel changes nothing', (tester) async {
    await openDialog(tester);
    await fill(tester, 'abcdef', 'abcdef');
    await tester.tap(find.byKey(const Key('password-cancel')));
    await tester.pumpAndSettle();

    expect(auth.calls, isEmpty);
    expect(find.text('Password changed.'), findsNothing);
  });

  testWidgets('Show reveals what was typed', (tester) async {
    await openDialog(tester);
    TextField field() => tester.widget<TextField>(
      find.descendant(of: find.byKey(const Key('password-new')), matching: find.byType(TextField)),
    );

    expect(field().obscureText, isTrue);
    await tester.tap(find.byKey(const Key('password-toggle')));
    await tester.pump();
    expect(field().obscureText, isFalse);
  });
}
