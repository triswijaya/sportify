import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/chat_ui.dart';

void main() {
  group('chatClock and chatDay', () {
    test('write the time and the day', () {
      expect(chatClock(DateTime(2026, 6, 10, 9, 5)), '09:05');
      expect(chatDay(DateTime(2026, 6, 10, 9, 5)), '10 JUN 2026');
    });
  });

  group('startsNewDay', () {
    final noon = DateTime(2026, 6, 10, 12);

    test('is true for the first message', () {
      expect(startsNewDay(noon, null), isTrue);
    });

    test('is false within the same day and true on the next', () {
      expect(startsNewDay(noon, DateTime(2026, 6, 10, 8)), isFalse);
      expect(startsNewDay(noon, DateTime(2026, 6, 9, 23, 59)), isTrue);
      expect(startsNewDay(noon, DateTime(2025, 6, 10, 12)), isTrue);
    });
  });

  group('ChatBubble', () {
    Future<void> pump(
      WidgetTester tester, {
      required bool mine,
      BubbleStatus status = BubbleStatus.sent,
      bool showName = false,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatBubble(
              keyPrefix: 't-',
              clientId: 'c1',
              body: 'See you at six',
              time: DateTime(2026, 6, 10, 18, 0).toUtc(),
              mine: mine,
              status: status,
              name: 'Rani',
              showName: showName,
              failure: 'Too long.',
              onDiscard: () {},
            ),
          ),
        ),
      );
    }

    testWidgets('mine shows a double check once sent', (tester) async {
      await pump(tester, mine: true);
      expect(find.text('See you at six'), findsOneWidget);
      expect(find.byIcon(Icons.done_all), findsOneWidget);
    });

    testWidgets('theirs shows a letter, and the name only in a group', (tester) async {
      await pump(tester, mine: false);
      expect(find.text('R'), findsOneWidget);
      expect(find.text('Rani'), findsNothing);

      await pump(tester, mine: false, showName: true);
      expect(find.text('Rani'), findsOneWidget);
    });

    testWidgets('a message on its way shows a clock, a queued one says it is waiting', (tester) async {
      await pump(tester, mine: true, status: BubbleStatus.sending);
      expect(find.byKey(const Key('t-sending-c1')), findsOneWidget);

      await pump(tester, mine: true, status: BubbleStatus.queued);
      expect(find.byKey(const Key('t-queued-c1')), findsOneWidget);
      expect(find.text('Waiting for connection'), findsOneWidget);
    });

    testWidgets('a refused message says why and can be discarded', (tester) async {
      await pump(tester, mine: true, status: BubbleStatus.failed);
      expect(find.text('Too long.'), findsOneWidget);
      expect(find.byKey(const Key('t-discard-c1')), findsOneWidget);
    });
  });
}
