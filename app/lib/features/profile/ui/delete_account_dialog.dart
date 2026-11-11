import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../state/profile_providers.dart';

/// Asks twice before an account goes: the dialog itself, then typing the username.
class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key, required this.username});

  final String username;

  @override
  ConsumerState<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  final _name = TextEditingController();
  var _working = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
    });
    final error = await deleteMyAccount(ref);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _working = false;
        _error = error;
      });
      return;
    }
    // The dialog lives above the home page, so close it before signing out removes the page below.
    final auth = ref.read(authControllerProvider.notifier);
    Navigator.of(context).pop();
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This deletes your profile, matches, chats and the games you host. '
              'It cannot be undone.',
            ),
            const SizedBox(height: 16),
            Text('Type ${widget.username} to confirm.'),
            const SizedBox(height: 8),
            TextField(
              key: const Key('delete-name'),
              controller: _name,
              enabled: !_working,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(hintText: widget.username, isDense: true),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                key: const Key('delete-error'),
                style: TextStyle(color: error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('delete-cancel'),
          onPressed: _working ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('delete-confirm'),
          style: TextButton.styleFrom(foregroundColor: error),
          onPressed: !_working && _name.text.trim() == widget.username ? _delete : null,
          child: _working
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Delete'),
        ),
      ],
    );
  }
}
