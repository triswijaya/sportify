import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

// The pieces both chats are made of: the bar on top, the bubbles, the day dividers and the box to write in.
// They look the same, so a person in a game chat and in a direct chat is in the same place.

const _slate = Color(0xFF94A3B8);
const _bubbleTheirs = Color(0xFF0D2A4E);
const _bubbleMine = Color(0xFF0D3320);
const _cream = SportifyColors.cream;

/// "09:05", from a local time.
String chatClock(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(at.hour)}:${two(at.minute)}';
}

const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

/// "10 JUN 2026", the label above the first message of a day. [at] is local time.
String chatDay(DateTime at) => '${at.day} ${_months[at.month - 1]} ${at.year}';

/// Whether [at] is on another day than [before], so a divider goes between them. Both are local times.
bool startsNewDay(DateTime at, DateTime? before) =>
    before == null || before.year != at.year || before.month != at.month || before.day != at.day;

/// The page: navy, with the bar on top and the box to write in at the bottom, under the keyboard.
class ChatScaffold extends StatelessWidget {
  const ChatScaffold({super.key, required this.header, required this.body, required this.input});

  final Widget header;
  final Widget body;
  final Widget input;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: Scaffold(
        backgroundColor: SportifyColors.navy,
        body: Column(
          children: [
            header,
            Expanded(child: body),
            input,
          ],
        ),
      ),
    );
  }
}

/// The blue bar: back, a round letter, the name and a line under it.
class ChatHeader extends StatelessWidget {
  const ChatHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, math.max(top - 4, 40), 16, 12),
      decoration: BoxDecoration(
        color: SportifyColors.blue,
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Back',
            excludeSemantics: true,
            child: Material(
              color: SportifyColors.blue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: InkWell(
                key: const Key('chat-back'),
                onTap: () => Navigator.of(context).maybePop(),
                borderRadius: BorderRadius.circular(12),
                child: const SizedBox(width: 36, height: 36, child: Icon(Icons.chevron_left, size: 22, color: _cream)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ChatAvatar(name: title, size: 40, ring: 0.4, ringWidth: 2),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _cream, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _slate, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// There are no photos yet, so a person is a letter on the brand blue, ringed in green.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({super.key, required this.name, required this.size, this.ring = 0.25, this.ringWidth = 1});

  final String name;
  final double size;
  final double ring;
  final double ringWidth;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: SportifyColors.navy,
      border: Border.all(
        color: SportifyColors.green.withValues(alpha: ring),
        width: ringWidth,
      ),
    ),
    child: Text(
      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
      style: TextStyle(color: _cream, fontSize: size * 0.42, fontWeight: FontWeight.w800),
    ),
  );
}

/// A line, the day, a line.
class DayDivider extends StatelessWidget {
  const DayDivider(this.at, {super.key});

  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 1, color: Colors.white.withValues(alpha: 0.08)));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              chatDay(at),
              style: const TextStyle(color: _slate, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1),
            ),
          ),
          line,
        ],
      ),
    );
  }
}

/// Where a message I wrote has got to.
enum BubbleStatus { sent, sending, queued, failed }

/// One message. Theirs sit on the left with a letter and, in a group, a name; mine on the right in green.
/// [keyPrefix] keeps the keys of the two chats apart.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.keyPrefix,
    required this.clientId,
    required this.body,
    required this.time,
    required this.mine,
    required this.status,
    required this.onDiscard,
    this.name,
    this.showName = false,
    this.failure,
  });

  final String keyPrefix;
  final String clientId;
  final String body;
  final DateTime time;
  final bool mine;
  final BubbleStatus status;
  final VoidCallback onDiscard;

  /// Who wrote it. Shown over their bubble when [showName] is set (a group), and as the letter beside it.
  final String? name;
  final bool showName;

  /// Why a failed message was refused.
  final String? failure;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final green = SportifyColors.green;
    final bubble = Container(
      key: Key('${keyPrefix}msg-$clientId'),
      constraints: BoxConstraints(maxWidth: width * 0.72),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: mine ? _bubbleMine : _bubbleTheirs,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(mine ? 18 : 5),
          bottomRight: Radius.circular(mine ? 5 : 18),
        ),
        border: Border.all(color: mine ? green.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.08)),
      ),
      child: Text(
        body,
        style: const TextStyle(color: _cream, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.4),
      ),
    );

    Widget meta() {
      final clock = Text(
        chatClock(time.toLocal()),
        style: const TextStyle(color: _slate, fontSize: 10, fontWeight: FontWeight.w600),
      );
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            clock,
            if (mine && status == BubbleStatus.sent) ...[
              const SizedBox(width: 4),
              Icon(Icons.done_all, size: 12, color: green),
            ],
            if (mine && status == BubbleStatus.sending) ...[
              const SizedBox(width: 4),
              Icon(Icons.schedule, key: Key('${keyPrefix}sending-$clientId'), size: 12, color: _slate),
            ],
          ],
        ),
      );
    }

    final column = Column(
      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (!mine && showName && name != null)
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 3),
            child: Text(
              name!,
              style: const TextStyle(color: _slate, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        bubble,
        meta(),
        if (mine && status == BubbleStatus.queued) _QueuedNote(keyPrefix: keyPrefix, clientId: clientId),
        if (mine && status == BubbleStatus.failed)
          _FailedNote(keyPrefix: keyPrefix, clientId: clientId, failure: failure, onDiscard: onDiscard),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: ChatAvatar(name: name ?? '', size: 28),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(child: column),
        ],
      ),
    );
  }
}

/// A message that could not reach the server. It is kept on the device and goes out by itself when the
/// connection returns, so there is nothing for the person to do.
class _QueuedNote extends StatelessWidget {
  const _QueuedNote({required this.keyPrefix, required this.clientId});

  final String keyPrefix;
  final String clientId;

  @override
  Widget build(BuildContext context) => Padding(
    key: Key('${keyPrefix}queued-$clientId'),
    padding: const EdgeInsets.only(top: 3),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.schedule, size: 12, color: _slate),
        SizedBox(width: 4),
        Text('Waiting for connection', style: TextStyle(color: _slate, fontSize: 11)),
      ],
    ),
  );
}

/// A message the server refused. Sending it again would be refused again, so the only choice is to remove it.
class _FailedNote extends StatelessWidget {
  const _FailedNote({required this.keyPrefix, required this.clientId, required this.failure, required this.onDiscard});

  final String keyPrefix;
  final String clientId;
  final String? failure;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    const error = Color(0xFFF87171);
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 13, color: error),
          const SizedBox(width: 4),
          Flexible(
            child: Text(failure ?? 'Not sent.', style: const TextStyle(color: error, fontSize: 11)),
          ),
          const SizedBox(width: 8),
          InkWell(
            key: Key('${keyPrefix}discard-$clientId'),
            onTap: onDiscard,
            child: const Text(
              'Discard',
              style: TextStyle(color: error, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

/// The box to write in, with the send button. It is off until there is something to send.
class ChatInput extends StatelessWidget {
  const ChatInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.inputKey,
    required this.sendKey,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final Key inputKey;
  final Key sendKey;

  @override
  Widget build(BuildContext context) {
    final bottom = math.max(MediaQuery.paddingOf(context).bottom, 14.0);
    return Container(
      padding: EdgeInsets.fromLTRB(14, 10, 14, bottom),
      decoration: BoxDecoration(
        color: SportifyColors.blue,
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              key: inputKey,
              controller: controller,
              focusNode: focusNode,
              minLines: 1,
              maxLines: 4,
              maxLength: 2000,
              textInputAction: TextInputAction.send,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => onSend(),
              cursorColor: SportifyColors.lime,
              style: const TextStyle(color: _cream, fontSize: 14, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: 'Type a message...',
                hintStyle: const TextStyle(color: _slate, fontSize: 14, fontWeight: FontWeight.w600),
                counterText: '',
                filled: true,
                fillColor: SportifyColors.blue,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                border: _border(),
                enabledBorder: _border(),
                focusedBorder: _border(const Color(0xFF8ACD7E).withValues(alpha: 0.6)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final ready = value.text.trim().isNotEmpty;
              return IconButton(
                key: sendKey,
                tooltip: 'Send',
                onPressed: ready ? onSend : null,
                icon: Icon(Icons.send, size: 18, color: ready ? SportifyColors.green : _slate),
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(40),
                  backgroundColor: SportifyColors.blue,
                  disabledBackgroundColor: SportifyColors.blue,
                  shape: const CircleBorder(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  OutlineInputBorder _border([Color? color]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(20),
    borderSide: BorderSide(color: color ?? const Color(0xFF8ACD7E).withValues(alpha: 0.243)),
  );
}

/// Sits above the oldest message shown when the server has older ones. Loads them only when tapped,
/// so opening a chat never downloads more than the latest page.
class OlderMessagesButton extends StatelessWidget {
  const OlderMessagesButton({super.key, required this.loading, required this.failed, required this.onPressed});

  final bool loading;
  final bool failed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Center(
      child: loading
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: SportifyColors.lime),
            )
          : TextButton(
              key: const Key('load-older'),
              onPressed: onPressed,
              style: TextButton.styleFrom(foregroundColor: SportifyColors.lime, minimumSize: const Size(48, 48)),
              child: Text(failed ? 'Could not load. Try again' : 'Load earlier messages'),
            ),
    ),
  );
}

/// Shown when the server cannot be reached and what is on screen is the saved copy.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('offline-banner'),
      color: SportifyColors.lime.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.cloud_off, size: 16, color: SportifyColors.lime),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Offline. Showing saved messages.',
                style: TextStyle(color: SportifyColors.cream, fontSize: 13),
              ),
            ),
            TextButton(
              key: const Key('offline-retry'),
              style: TextButton.styleFrom(foregroundColor: SportifyColors.lime),
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
