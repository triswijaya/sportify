import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/state/chat_controller.dart';
import 'package:sportify/features/chat/ui/conversation_page.dart';

import '../../support/fake_chat_repository.dart';

void main() {
  late FakeChatRepository repo;
  var ids = 0;

  /// A 402 x 874 phone screen with the conversation open.
  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWithValue('me'),
          clientIdGeneratorProvider.overrideWithValue(() => 'cid-${++ids}'),
        ],
        child: MaterialApp(theme: buildTheme(), home: const ConversationPage(otherId: 'them', name: 'Rani')),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    ids = 0;
    repo = FakeChatRepository();
  });

  Finder bubble(String clientId) => find.byKey(Key('msg-$clientId'));
  final input = find.byKey(const Key('message-input'));
  final send = find.byKey(const Key('send'));

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(input, text);
    await tester.pump();
  }

  group('the conversation', () {
    testWidgets('is titled with the other person\'s name', (tester) async {
      await pumpPage(tester);
      expect(find.descendant(of: find.byType(AppBar), matching: find.text('Rani')), findsOneWidget);
    });

    testWidgets('shows the history, mine on the right and theirs on the left', (tester) async {
      repo.history['them'] = [theirs(1, 'Hello', clientId: 't1'), mine(2, 'Hi Rani', clientId: 'm1')];
      await pumpPage(tester);

      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Hi Rani'), findsOneWidget);
      expect(tester.getCenter(bubble('m1')).dx, greaterThan(tester.getCenter(bubble('t1')).dx));
    });

    testWidgets('invites the first message when there is none yet', (tester) async {
      await pumpPage(tester);
      expect(find.text('Say hi to Rani'), findsOneWidget);
    });

    testWidgets('a message that arrives live appears without reloading', (tester) async {
      await pumpPage(tester);
      repo.deliver('them', theirs(1, 'Are you free Saturday?'));
      await tester.pumpAndSettle();

      expect(find.text('Are you free Saturday?'), findsOneWidget);
      expect(find.text('Say hi to Rani'), findsNothing);
    });

    testWidgets('a failed load shows the reason and Try again recovers', (tester) async {
      repo.fetchError = StateError('offline');
      await pumpPage(tester);
      expect(find.text('Could not load the conversation.'), findsOneWidget);

      repo
        ..fetchError = null
        ..history['them'] = [theirs(1, 'Hello')];
      await tester.tap(find.byKey(const Key('conversation-retry')));
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
    });
  });

  group('writing', () {
    testWidgets('Send is off until there is something to send', (tester) async {
      await pumpPage(tester);
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await type(tester, '   ');
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await type(tester, 'Hello');
      expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    });

    testWidgets('the message shows at once, the field clears, and the request goes out', (tester) async {
      repo.hold = Completer<void>();
      await pumpPage(tester);
      await type(tester, 'Hello Rani');
      await tester.tap(send);
      await tester.pump();

      expect(find.text('Hello Rani'), findsOneWidget); // on screen while the request is still open
      expect(find.byKey(const Key('sending-cid-1')), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(repo.sent.single, (to: 'them', body: 'Hello Rani', clientId: 'cid-1'));

      repo.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sending-cid-1')), findsNothing);
    });

    testWidgets('the keyboard\'s send key sends too', (tester) async {
      await pumpPage(tester);
      await tester.enterText(input, 'From the keyboard');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();

      expect(repo.sent.single.body, 'From the keyboard');
    });
  });

  group('when a message is not sent', () {
    testWidgets('it stays, says so, and tapping it tries again', (tester) async {
      repo.sendError = StateError('offline');
      await pumpPage(tester);
      await type(tester, 'Hello');
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Not sent. Check your connection.'), findsOneWidget);

      repo.sendError = null;
      await tester.tap(find.byKey(const Key('retry-cid-1')));
      await tester.pumpAndSettle();

      expect(find.text('Not sent. Check your connection.'), findsNothing);
      expect(find.text('Hello'), findsOneWidget); // still one bubble
      expect(repo.sent.map((s) => s.clientId), ['cid-1', 'cid-1']);
    });

    testWidgets('a refusal that cannot be fixed says why and offers no retry', (tester) async {
      repo.sendError = const ChatFailure(ChatFailureKind.notMatched, 'You can only message someone you matched with.');
      await pumpPage(tester);
      await type(tester, 'Hello');
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(find.text('You can only message someone you matched with.'), findsOneWidget);
      expect(find.byKey(const Key('retry-cid-1')), findsNothing);
    });
  });
}
