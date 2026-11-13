import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/snack.dart';
import '../../../core/theme.dart';
import '../../auth/state/auth_providers.dart';
import '../data/chat_models.dart';
import '../state/chat_controller.dart';
import 'conversation_page.dart';

const _fieldFill = Color(0xFF0D2A50);
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// When the last message was sent, as the list shows it: the time today, otherwise "11 Jun". [at] and [now] are local.
String chatTime(DateTime at, DateTime now) {
  if (at.year == now.year && at.month == now.month && at.day == now.day) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(at.hour)}:${two(at.minute)}';
  }
  return '${at.day} ${_months[at.month - 1]}';
}

/// The chat list: new matches to say hi to, then the conversations, the most recent first.
class ChatTab extends ConsumerStatefulWidget {
  const ChatTab({super.key});

  @override
  ConsumerState<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends ConsumerState<ChatTab> {
  String _query = '';

  Future<void> _open(Conversation c) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationPage(otherId: c.otherId, name: c.displayName),
      ),
    );
    // The latest message of this conversation may have changed while you were in it.
    ref.invalidate(conversationsProvider);
  }

  String _preview(Conversation c, String? me) {
    final body = c.lastBody;
    if (body == null) return 'Say hi to ${c.displayName}';
    return c.lastSenderId == me ? 'You: $body' : body;
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserIdProvider);
    final media = MediaQuery.of(context);
    final now = DateTime.now();

    final Widget body = ref
        .watch(conversationsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator(color: SportifyColors.lime)),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not load your chats.', style: TextStyle(color: SportifyColors.cream)),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('chats-retry'),
                  style: FilledButton.styleFrom(
                    backgroundColor: SportifyColors.lime,
                    foregroundColor: SportifyColors.navy,
                  ),
                  onPressed: () => ref.invalidate(conversationsProvider),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
          data: (chats) {
            if (chats.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chat_bubble_outline, size: 56, color: SportifyColors.lime),
                    SizedBox(height: 12),
                    Text('No matches yet. Keep swiping!', style: TextStyle(color: SportifyColors.cream)),
                  ],
                ),
              );
            }
            final words = _query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
            final shown = [
              for (final c in chats)
                if (words.every('${c.displayName} ${c.username}'.toLowerCase().contains)) c,
            ];
            final fresh = [
              for (final c in shown)
                if (c.lastBody == null) c,
            ];
            final talking = [
              for (final c in shown)
                if (c.lastBody != null) c,
            ];
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
              children: [
                _Search(onChanged: (v) => setState(() => _query = v)),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 60),
                    child: Center(
                      child: Text(
                        'No conversations match.',
                        style: TextStyle(color: SportifyColors.cream.withValues(alpha: 0.8), fontSize: 15),
                      ),
                    ),
                  ),
                if (fresh.isNotEmpty) ...[
                  _SectionLabel('New matches', fresh.length),
                  // As tall as the tallest card, whatever the font.
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(top: 2, bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final c in fresh)
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: _MatchCard(chat: c, onTap: () => _open(c)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (talking.isNotEmpty) ...[
                  _SectionLabel('Recent chats', talking.length),
                  for (final c in talking)
                    _ChatRow(
                      chat: c,
                      preview: _preview(c, me),
                      time: chatTime(c.lastAt!.toLocal(), now),
                      sentByMe: c.lastSenderId == me,
                      onTap: () => _open(c),
                    ),
                ],
              ],
            );
          },
        );

    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: ColoredBox(
        color: SportifyColors.navy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20, math.max(media.padding.top - 4, 40), 20, 14),
              child: Row(
                children: [
                  // Balances the bell, so the title is centred.
                  const SizedBox(width: 40),
                  const Expanded(
                    child: Text(
                      'Messages',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SportifyColors.cream,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Notifikasi',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.06),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
                      ),
                      child: InkWell(
                        key: const Key('chats-bell'),
                        onTap: () => showNotice(context, 'Belum ada notifikasi.'),
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.notifications_none,
                            size: 19,
                            color: SportifyColors.cream.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _Search extends StatelessWidget {
  const _Search({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border([Color? color]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: BorderSide(color: color ?? Colors.white.withValues(alpha: 0.10)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: TextField(
        key: const Key('chats-search'),
        onChanged: onChanged,
        style: const TextStyle(color: SportifyColors.cream, fontSize: 14),
        cursorColor: SportifyColors.lime,
        decoration: InputDecoration(
          hintText: 'Search conversations...',
          hintStyle: TextStyle(color: SportifyColors.cream.withValues(alpha: 0.4), fontSize: 14),
          filled: true,
          fillColor: _fieldFill,
          prefixIcon: Icon(Icons.search, size: 18, color: SportifyColors.cream.withValues(alpha: 0.4)),
          prefixIconConstraints: const BoxConstraints(minWidth: 42),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          constraints: const BoxConstraints(minHeight: 45, maxHeight: 45),
          border: border(),
          enabledBorder: border(),
          focusedBorder: border(SportifyColors.lime.withValues(alpha: 0.6)),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, this.count);

  final String text;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              color: SportifyColors.cream.withValues(alpha: 0.48),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.55,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: SportifyColors.cream.withValues(alpha: 0.55),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

/// There are no photos yet, so a person is a letter on the brand blue, ringed in green.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.size, required this.ring});

  final String name;
  final double size;
  final double ring;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: SportifyColors.blue,
      border: Border.all(color: SportifyColors.green.withValues(alpha: ring), width: 2),
    ),
    child: Text(
      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
      style: TextStyle(color: SportifyColors.cream, fontSize: size * 0.4, fontWeight: FontWeight.w800),
    ),
  );
}

class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.chat, required this.onTap});

  final Conversation chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final green = SportifyColors.green;
    return SizedBox(
      width: 100,
      child: Material(
        color: _fieldFill.withValues(alpha: 0.8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: InkWell(
          key: Key('match-${chat.otherId}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
            child: Column(
              children: [
                _Avatar(name: chat.displayName, size: 50, ring: 0.38),
                const SizedBox(height: 8),
                Text(
                  chat.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: SportifyColors.cream, fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '@${chat.username}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: SportifyColors.cream.withValues(alpha: 0.4), fontSize: 10),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: green.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: green.withValues(alpha: 0.26)),
                  ),
                  child: Text(
                    'Chat',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: green, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  const _ChatRow({
    required this.chat,
    required this.preview,
    required this.time,
    required this.sentByMe,
    required this.onTap,
  });

  final Conversation chat;
  final String preview;
  final String time;
  final bool sentByMe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Material(
      color: _fieldFill.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.055)),
      ),
      child: InkWell(
        key: Key('conversation-${chat.otherId}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              _Avatar(name: chat.displayName, size: 50, ring: 0.28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chat.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: SportifyColors.cream, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: SportifyColors.cream.withValues(alpha: 0.58), fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    time,
                    style: TextStyle(
                      color: SportifyColors.cream.withValues(alpha: 0.42),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  SizedBox(
                    height: 12,
                    child: sentByMe
                        ? Icon(Icons.check, size: 12, color: SportifyColors.cream.withValues(alpha: 0.22))
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
