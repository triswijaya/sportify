import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/env.dart';
import '../../../core/supabase.dart';

enum AccountFailureKind { unauthorized, network, unknown }

/// A failure the UI can show as is: the message is already for the user.
class AccountFailure implements Exception {
  const AccountFailure(this.kind, this.message);

  final AccountFailureKind kind;
  final String message;

  @override
  String toString() => 'AccountFailure($kind)';
}

/// Calls the `delete-account` Edge Function (supabase/functions/delete-account) over HTTPS.
/// The function deletes the account the token belongs to, so no id is sent.
class AccountRepository {
  const AccountRepository({
    required this._client,
    required this._baseUrl,
    required this._publishableKey,
    required this._accessToken,
  });

  final http.Client _client;
  final String _baseUrl;
  final String _publishableKey;
  final String? Function() _accessToken;

  /// Deletes my account and everything that belongs to it. It cannot be undone.
  Future<void> deleteAccount() async {
    final token = _accessToken();
    if (token == null) {
      throw const AccountFailure(AccountFailureKind.unauthorized, 'Your session expired. Sign in again and retry.');
    }

    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseUrl/functions/v1/delete-account'),
            headers: {'Authorization': 'Bearer $token', 'apikey': _publishableKey},
          )
          .timeout(const Duration(seconds: 30));
    } on http.ClientException {
      throw const AccountFailure(AccountFailureKind.network, "Couldn't reach the server. Check your connection.");
    } on TimeoutException {
      throw const AccountFailure(AccountFailureKind.network, "Couldn't reach the server. Check your connection.");
    }

    // Unknown answers get a generic message on purpose: server text can reveal internals.
    switch (response.statusCode) {
      case 200:
        return;
      case 401:
        throw const AccountFailure(AccountFailureKind.unauthorized, 'Your session expired. Sign in again and retry.');
      default:
        throw const AccountFailure(AccountFailureKind.unknown, "Couldn't delete your account. Try again.");
    }
  }
}

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return AccountRepository(
    client: client,
    baseUrl: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
    accessToken: () => ref.read(supabaseClientProvider).auth.currentSession?.accessToken,
  );
});
