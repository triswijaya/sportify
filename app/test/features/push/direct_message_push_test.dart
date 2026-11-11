import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/push/data/push_notifier.dart';

import '../../support/fake_chat_repository.dart';
import '../../support/fake_push.dart';

void main() {
  late FakeChatRepository chats;
  late FakePushNotifier push;
  late ProviderContainer container;
  final at = DateTime.utc(2026, 11, 11, 9);

  setUp(() {
    chats = FakeChatRepository();
    push = FakePushNotifier();
    container = ProviderContainer(
      overrides: [
        chatRepositoryProvider.overrideWithValue(chats),
        chatStoreProvider.overrideWithValue(MemoryChatStore()),
        pushNotifierProvider.overrideWithValue(push),
        currentUserIdProvider.overrideWithValue('me'),
      ],
    );
    addTearDown(container.dispose);
  });

  test('a one-to-one message the server stored is announced for pushing, by its server id', () async {
    await container.read(chatOutboxProvider).send('them', 'hello', 'c1', at);
    await pumpEventQueue();

    expect(push.calls, hasLength(1));
    expect(push.calls.single.kind, PushKind.directMessage);
    expect(push.calls.single.messageId, startsWith('srv-'));
  });

  test('a message that could not be sent is not announced', () async {
    chats.sendError = StateError('offline');
    await container.read(chatOutboxProvider).send('them', 'hello', 'c1', at);
    await pumpEventQueue();

    expect(push.calls, isEmpty);
  });
}
