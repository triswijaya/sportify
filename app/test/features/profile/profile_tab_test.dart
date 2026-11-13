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
import 'package:sportify/features/profile/ui/edit_profile_page.dart';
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
  late FakeProfileRepository profiles;
  late FakeAuthRepository auth;
  late FakeAccountRepository account;

  Future<void> pumpTab(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          accountRepositoryProvider.overrideWithValue(account),
          profileRepositoryProvider.overrideWithValue(profiles),
          sessionProvider.overrideWith((ref) => Stream.value(_session)),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: ProfileTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    auth = FakeAuthRepository();
    account = FakeAccountRepository();
    profiles = FakeProfileRepository(
      profile: const Profile(
        id: 'user-1',
        username: 'tris',
        displayName: 'Tris',
        bio: 'Plays on Sundays',
        goals: {PlayGoal.getFitter, PlayGoal.hostGames},
      ),
    )..mySports = const [SportPick('badminton', SkillLevel.advanced), SportPick('running', SkillLevel.beginner)];
  });

  testWidgets('shows who I am, my sports with levels, and my goals', (tester) async {
    await pumpTab(tester);

    expect(find.text('Tris'), findsOneWidget);
    expect(find.text('@tris'), findsOneWidget);
    expect(find.text('Plays on Sundays'), findsOneWidget);
    expect(find.text('BADMINTON'), findsOneWidget);
    expect(find.text('COMPETITIVE'), findsOneWidget); // advanced
    expect(find.text('RUNNING'), findsOneWidget);
    expect(find.text('BEGINNER'), findsOneWidget);
    expect(find.text('Get Fitter'), findsOneWidget);
    expect(find.text('Host Games'), findsOneWidget);
  });

  testWidgets('without a bio there is no empty line for it', (tester) async {
    profiles.profile = const Profile(id: 'user-1', username: 'tris', displayName: 'Tris');
    await pumpTab(tester);

    expect(find.text('Tris'), findsOneWidget);
    expect(find.byKey(const Key('profile-bio')), findsNothing);
  });

  testWidgets('sports that cannot be loaded say so and Try again recovers', (tester) async {
    final failing = _FailingSports(profiles.profile!);
    profiles = failing;
    await pumpTab(tester);
    expect(find.text('Could not load your sports.'), findsOneWidget);

    failing.fail = false;
    failing.mySports = const [SportPick('badminton', SkillLevel.pro)];
    await tester.tap(find.byKey(const Key('profile-sports-retry')));
    await tester.pumpAndSettle();
    expect(find.text('PRO'), findsOneWidget);
  });

  testWidgets('Sign out signs out', (tester) async {
    await pumpTab(tester);
    await tester.tap(find.byKey(const Key('profile-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-signout')));
    await tester.pump();

    expect(auth.calls, ['signOut']);
  });

  group('delete account', () {
    Future<void> openDialog(WidgetTester tester) async {
      await pumpTab(tester);
      await tester.tap(find.byKey(const Key('profile-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-delete')));
      await tester.pumpAndSettle();
    }

    Finder confirm() => find.byKey(const Key('delete-confirm'));
    Future<void> typeName(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(const Key('delete-name')), text);
      await tester.pump();
    }

    testWidgets('asks first, says what goes, and cannot be confirmed yet', (tester) async {
      await openDialog(tester);

      expect(find.text('Delete your account?'), findsOneWidget);
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(tester.widget<TextButton>(confirm()).onPressed, isNull);
      expect(account.deleteCalls, 0);
    });

    testWidgets('only my exact username unlocks the button', (tester) async {
      await openDialog(tester);

      await typeName(tester, 'tri');
      expect(tester.widget<TextButton>(confirm()).onPressed, isNull);
      await typeName(tester, 'somebody');
      expect(tester.widget<TextButton>(confirm()).onPressed, isNull);
      await typeName(tester, 'tris');
      expect(tester.widget<TextButton>(confirm()).onPressed, isNotNull);
    });

    testWidgets('Cancel deletes nothing', (tester) async {
      await openDialog(tester);
      await typeName(tester, 'tris');
      await tester.tap(find.byKey(const Key('delete-cancel')));
      await tester.pumpAndSettle();

      expect(find.text('Delete your account?'), findsNothing);
      expect(account.deleteCalls, 0);
      expect(auth.calls, isEmpty);
    });

    testWidgets('confirming deletes the account, closes the dialog and signs out', (tester) async {
      await openDialog(tester);
      await typeName(tester, 'tris');
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(account.deleteCalls, 1);
      expect(auth.calls, ['signOut']);
      expect(find.text('Delete your account?'), findsNothing);
    });

    testWidgets('a failure stays on the dialog with the reason, signs nobody out, and can be retried', (tester) async {
      account.error = const AccountFailure(AccountFailureKind.unknown, "Couldn't delete your account. Try again.");
      await openDialog(tester);
      await typeName(tester, 'tris');
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(find.text('Delete your account?'), findsOneWidget);
      expect(find.text("Couldn't delete your account. Try again."), findsOneWidget);
      expect(auth.calls, isEmpty);
      expect(tester.widget<TextButton>(confirm()).onPressed, isNotNull);

      account.error = null;
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(account.deleteCalls, 2);
      expect(auth.calls, ['signOut']);
    });

    testWidgets('an error nobody expected still gets a message', (tester) async {
      account.error = StateError('boom');
      await openDialog(tester);
      await typeName(tester, 'tris');
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(find.text("Couldn't delete your account. Try again."), findsOneWidget);
    });

    testWidgets('while the request is open the buttons are off, so it is sent once', (tester) async {
      account.hold = Completer<void>();
      await openDialog(tester);
      await typeName(tester, 'tris');
      await tester.tap(confirm());
      await tester.pump();

      expect(tester.widget<TextButton>(confirm()).onPressed, isNull);
      expect(tester.widget<TextButton>(find.byKey(const Key('delete-cancel'))).onPressed, isNull);
      expect(account.deleteCalls, 1);

      account.hold!.complete();
      await tester.pumpAndSettle();
      expect(account.deleteCalls, 1);
    });
  });

  group('edit', () {
    Future<void> openEdit(WidgetTester tester) async {
      await pumpTab(tester);
      await tester.tap(find.byKey(const Key('profile-edit')));
      await tester.pumpAndSettle();
    }

    testWidgets('opens with what I have now', (tester) async {
      await openEdit(tester);

      expect(find.byType(EditProfilePage), findsOneWidget);
      String typed(String key) => tester
          .widget<EditableText>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText)))
          .controller
          .text;
      expect(typed('edit-name'), 'Tris');
      expect(typed('edit-bio'), 'Plays on Sundays');
    });

    testWidgets('shows the username, which cannot be changed, and goes back without saving', (tester) async {
      await openEdit(tester);

      expect(tester.widget<Text>(find.byKey(const Key('edit-username'))).data, 'tris');
      // Left like the other fields, not centred in the card.
      expect(
        tester.getTopLeft(find.byKey(const Key('edit-username'))).dx,
        tester.getTopLeft(find.byKey(const Key('edit-name'))).dx,
      );
      expect(
        find.descendant(of: find.byKey(const Key('edit-username')), matching: find.byType(EditableText)),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('edit-back')));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfilePage), findsNothing);
    });

    testWidgets('saving changes the profile on screen and goes back', (tester) async {
      await openEdit(tester);
      await tester.enterText(find.byKey(const Key('edit-name')), '  Tris W  ');
      await tester.enterText(find.byKey(const Key('edit-bio')), 'Evening player');
      await tester.tap(find.byKey(const Key('edit-save')));
      await tester.pumpAndSettle();

      expect(profiles.updateCalls.single, (displayName: 'Tris W', bio: 'Evening player'));
      expect(find.byType(EditProfilePage), findsNothing);
      expect(find.text('Tris W'), findsOneWidget);
      expect(find.text('Evening player'), findsOneWidget);
    });

    testWidgets('a blank bio is saved as no bio', (tester) async {
      await openEdit(tester);
      await tester.enterText(find.byKey(const Key('edit-bio')), '   ');
      await tester.tap(find.byKey(const Key('edit-save')));
      await tester.pumpAndSettle();

      expect(profiles.updateCalls.single.bio, isNull);
      expect(find.byKey(const Key('profile-bio')), findsNothing);
    });

    testWidgets('a blank name is refused before anything is sent', (tester) async {
      await openEdit(tester);
      await tester.enterText(find.byKey(const Key('edit-name')), '   ');
      await tester.tap(find.byKey(const Key('edit-save')));
      await tester.pumpAndSettle();

      expect(find.text('Enter a name.'), findsOneWidget);
      expect(profiles.updateCalls, isEmpty);
    });

    testWidgets('a refusal stays on the form with the reason', (tester) async {
      profiles.updateError = const ProfileFailure(
        ProfileFailureKind.invalidProfile,
        'Check your name, username and bio.',
      );
      await openEdit(tester);
      await tester.tap(find.byKey(const Key('edit-save')));
      await tester.pumpAndSettle();

      expect(find.byType(EditProfilePage), findsOneWidget);
      expect(find.text('Check your name, username and bio.'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const Key('edit-save'))).onPressed, isNotNull);
    });

    testWidgets('a dropped connection says so', (tester) async {
      profiles.updateError = StateError('offline');
      await openEdit(tester);
      await tester.tap(find.byKey(const Key('edit-save')));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't save. Check your connection."), findsOneWidget);
    });
  });
}

/// A repository whose sports fail to load until [fail] is turned off.
class _FailingSports extends FakeProfileRepository {
  _FailingSports(Profile profile) : super(profile: profile);

  bool fail = true;

  @override
  Future<List<SportPick>> fetchMySports(String userId) async {
    if (fail) throw StateError('offline');
    return mySports;
  }
}
