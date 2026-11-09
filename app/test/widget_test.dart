import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/app.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/auth/ui/auth_page.dart';
import 'package:sportify/features/home/ui/home_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/fake_auth_repository.dart';

final _session = Session(
  accessToken: 'token',
  tokenType: 'bearer',
  user: User(
    id: 'user-1',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-11-09T00:00:00Z',
  ),
);

Widget _app(Stream<Session?> sessions, FakeAuthRepository repo) => ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => sessions),
      ],
      child: const SportifyApp(),
    );

void main() {
  testWidgets('shows a spinner until the session is known', (tester) async {
    final never = Stream<Session?>.multi((_) {});
    await tester.pumpWidget(_app(never, FakeAuthRepository()));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('signed out: opens on the sign-in page', (tester) async {
    await tester.pumpWidget(_app(Stream.value(null), FakeAuthRepository()));
    await tester.pump();

    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
  });

  testWidgets('signed in: opens on the home page', (tester) async {
    await tester.pumpWidget(_app(Stream.value(_session), FakeAuthRepository()));
    await tester.pump();

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AuthPage), findsNothing);
  });

  testWidgets('the app follows the session: signing out returns to the sign-in page', (tester) async {
    final sessions = Stream<Session?>.fromIterable([_session, null]);
    await tester.pumpWidget(_app(sessions, FakeAuthRepository()));
    await tester.pumpAndSettle();

    expect(find.byType(AuthPage), findsOneWidget);
  });

  testWidgets('the sign-out button asks the repository to sign out', (tester) async {
    final repo = FakeAuthRepository();
    await tester.pumpWidget(_app(Stream.value(_session), repo));
    await tester.pump();

    await tester.tap(find.byTooltip('Keluar'));
    await tester.pump();

    expect(repo.calls, ['signOut']);
  });
}
