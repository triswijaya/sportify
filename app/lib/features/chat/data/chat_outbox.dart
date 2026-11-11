import 'dart:async';
import 'dart:math';

import 'chat_models.dart';
import 'chat_repository.dart';
import 'chat_store.dart';

/// The prefix under which game chat keeps its entries in the shared store. A user id or game id is a
/// UUID and never contains a colon, so the two kinds cannot be mistaken for each other.
const gameOutboxPrefix = 'game:';

/// What the outbox needs to know about a refused send, whichever chat it was for.
abstract interface class SendFailure implements Exception {
  /// Whether sending the same message again could work. A refusal by the database rules would be
  /// refused again; a dropped connection may not be.
  bool get retryable;

  /// For the person to read.
  String get message;
}

/// What happened to a message in the outbox.
sealed class OutboxEvent<M> {
  const OutboxEvent(this.clientId);

  final String clientId;
}

/// The server stored it.
final class OutboxSent<M> extends OutboxEvent<M> {
  const OutboxSent(super.clientId, this.message);

  final M message;
}

/// The server could not be reached. The message is kept and sent again later.
final class OutboxDeferred<M> extends OutboxEvent<M> {
  const OutboxDeferred(super.clientId);
}

/// The server refused it for good. It will not be sent again.
final class OutboxRefused<M> extends OutboxEvent<M> {
  const OutboxRefused(super.clientId, this.reason);

  final String reason;
}

/// Sends messages and keeps them safe until the server has them.
///
/// A message is written to the [ChatStore] before the server is asked, so closing the
/// app mid-send loses nothing, and what is left is sent the next time the app opens.
/// Messages go out in the order they were written; if the connection is down, the first
/// one that fails holds back the ones after it, so none overtakes another. Every try
/// uses the message's client id, so a message that did arrive but whose answer was lost
/// is stored once, not twice.
///
/// It serves any chat: [_send] stores one message on the server and answers with it, and the
/// entries' `otherId` is whoever or whatever the message is for (a person, or a game).
class Outbox<M> {
  Outbox({
    required this._send,
    required this.store,
    required this._ownerId,
    this.prefix = '',
    Duration Function(int failures)? retryDelay,
  }) : _retryDelay = retryDelay ?? defaultRetryDelay;

  /// How many times a message may be answered with a server error before it is given up
  /// on, so one message the server can never take does not block the queue forever.
  /// Failing to reach the server at all is never given up on.
  static const maxServerErrors = 5;

  /// 2, 4, 8, 16, 32 seconds, then a minute between tries.
  static Duration defaultRetryDelay(int failures) => Duration(seconds: min(60, 2 << (failures - 1)));

  final Future<M> Function(String otherId, String body, String clientId) _send;

  /// All outboxes of a user share one store. An entry is kept under `prefix + target`, and an outbox
  /// sends only the entries of its own kind: those with its prefix, or, with none, those without any.
  final String prefix;
  final ChatStore store;
  final String? Function() _ownerId;
  final Duration Function(int failures) _retryDelay;

  final _events = StreamController<OutboxEvent<M>>.broadcast();
  Timer? _timer;
  var _flushing = false;
  var _again = false; // a flush was asked for while one was running
  var _failures = 0;
  var _disposed = false;

  Stream<OutboxEvent<M>> get events => _events.stream;

  /// How an entry for [target] is kept in the store, for looking it up there.
  String keyFor(String target) => '$prefix$target';

  bool _owns(String key) => prefix.isEmpty ? !key.contains(':') : key.startsWith(prefix);

  /// Saves the message, then tries to send it (and anything waiting before it).
  Future<void> send(String otherId, String body, String clientId, DateTime createdAt) async {
    final owner = _ownerId();
    if (owner == null) return;
    await store.enqueue(owner, OutboxEntry(clientId: clientId, otherId: keyFor(otherId), body: body, createdAt: createdAt));
    await flush();
  }

  /// Sends everything waiting, oldest first.
  Future<void> flush() async {
    if (_disposed) return;
    if (_flushing) {
      _again = true; // the running flush will look again when it is done
      return;
    }
    _flushing = true;
    _timer?.cancel();
    try {
      do {
        _again = false;
        await _drain();
      } while (_again && !_disposed);
    } finally {
      _flushing = false;
    }
  }

  /// Try now, for example because the connection came back.
  void kick() {
    _timer?.cancel();
    unawaited(flush());
  }

  Future<void> _drain() async {
    final owner = _ownerId();
    if (owner == null) return;

    final entries = [
      for (final e in await store.outbox(owner))
        if (_owns(e.otherId)) e,
    ];
    for (final (index, entry) in entries.indexed) {
      if (_disposed) return;
      if (entry.status != OutboxStatus.queued) continue; // refused before; not retried

      try {
        final stored = await _send(entry.otherId.substring(prefix.length), entry.body, entry.clientId);
        await store.removeFromOutbox(owner, entry.clientId);
        _failures = 0;
        _emit(OutboxSent<M>(entry.clientId, stored));
      } on SendFailure catch (failure) {
        final giveUp = !failure.retryable || entry.attempts + 1 >= maxServerErrors;
        if (giveUp) {
          final reason = failure.retryable ? 'The server could not take this message.' : failure.message;
          await store.markOutboxFailed(owner, entry.clientId, reason);
          _emit(OutboxRefused<M>(entry.clientId, reason));
          continue; // do not let one refused message hold up the others
        }
        await _defer(owner, entry, entries.skip(index + 1));
        return;
      } catch (_) {
        await _defer(owner, entry, entries.skip(index + 1));
        return; // the connection is down: stop here so later messages cannot overtake this one
      }
    }
  }

  /// [heldBack] are the messages behind the failed one. They are not tried (so none
  /// overtakes it), but they are waiting too, and the screen needs to know that.
  Future<void> _defer(String owner, OutboxEntry entry, Iterable<OutboxEntry> heldBack) async {
    await store.markAttempt(owner, entry.clientId);
    _failures++;
    _emit(OutboxDeferred<M>(entry.clientId));
    for (final waiting in heldBack) {
      if (waiting.status == OutboxStatus.queued) _emit(OutboxDeferred<M>(waiting.clientId));
    }
    if (!_disposed) _timer = Timer(_retryDelay(_failures), () => unawaited(flush()));
  }

  void _emit(OutboxEvent<M> event) {
    if (!_events.isClosed) _events.add(event);
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_events.close());
  }
}

/// The outbox of one-to-one chat.
class ChatOutbox extends Outbox<Message> {
  ChatOutbox({
    required ChatRepository repo,
    required super.store,
    required super.ownerId,
    super.retryDelay,
  }) : super(send: repo.send);
}
