import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/state/profile_providers.dart';
import '../data/open_play.dart';
import '../state/open_play_controller.dart';

/// The form for hosting a game, or, with [editing], for changing one (the sport then stays as it is).
/// Pops with `true` once the game is saved.
class CreateOpenPlayPage extends ConsumerStatefulWidget {
  const CreateOpenPlayPage({super.key, this.editing});

  final OpenPlay? editing;

  @override
  ConsumerState<CreateOpenPlayPage> createState() => _CreateOpenPlayPageState();
}

class _CreateOpenPlayPageState extends ConsumerState<CreateOpenPlayPage> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.editing?.title);
  late final _venue = TextEditingController(text: widget.editing?.venueName);
  late String? _sport = widget.editing?.sportSlug;
  late DateTime? _startsAt = widget.editing?.startsAt.toLocal();
  late var _maxPlayers = widget.editing?.maxPlayers ?? 4;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    super.dispose();
  }

  Future<void> _pickStart(FormFieldState<DateTime> field) async {
    final now = DateTime.now();
    final initial = field.value ?? DateTime(now.year, now.month, now.day + 1, 18);
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (time == null) return;
    _startsAt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    field.didChange(_startsAt);
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final controller = ref.read(openPlayControllerProvider.notifier);
    final editing = widget.editing;
    final error = editing == null
        ? await controller.create(
            sport: _sport!,
            title: _title.text.trim(),
            startsAt: _startsAt!,
            venue: _venue.text.trim(),
            maxPlayers: _maxPlayers,
          )
        : await controller.update(
            editing.id,
            title: _title.text.trim(),
            startsAt: _startsAt!,
            venue: _venue.text.trim(),
            maxPlayers: _maxPlayers,
          );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sports = ref.watch(sportsProvider).value ?? const [];
    final editing = widget.editing;
    // Players already in cannot be squeezed out, so the capacity stops there.
    final minPlayers = editing?.players ?? 2;

    return Scaffold(
      appBar: AppBar(title: Text(editing == null ? 'Create game' : 'Edit game')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                key: const Key('create-title'),
                controller: _title,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. Morning badminton'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Give the game a title.' : null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: const Key('create-sport'),
                // Not in the list yet while the sports load; asking for a value that is not an item would fail.
                initialValue: sports.any((s) => s.slug == _sport) ? _sport : null,
                decoration: const InputDecoration(labelText: 'Sport'),
                items: [for (final s in sports) DropdownMenuItem(value: s.slug, child: Text(s.name))],
                // People joined a game of this sport, so it cannot change.
                onChanged: editing == null ? (v) => setState(() => _sport = v) : null,
                validator: (v) => editing == null && v == null ? 'Choose a sport.' : null,
              ),
              const SizedBox(height: 20),
              FormField<DateTime>(
                key: const Key('create-when'),
                initialValue: _startsAt,
                validator: (v) {
                  if (v == null) return 'Choose a date and time.';
                  return v.isAfter(DateTime.now()) ? null : 'The start time must be in the future.';
                },
                builder: (field) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('create-when-pick'),
                      onPressed: () => _pickStart(field),
                      icon: const Icon(Icons.schedule),
                      label: Text(field.value == null ? 'Date and time' : formatStart(field.value!)),
                    ),
                    if (field.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 12),
                        child: Text(
                          field.errorText!,
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                key: const Key('create-venue'),
                controller: _venue,
                maxLength: 80,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Venue', hintText: 'e.g. GOR Senayan'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Say where the game is.' : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: Text('Players (including you)', style: theme.textTheme.bodyLarge)),
                  IconButton(
                    key: const Key('create-players-minus'),
                    tooltip: 'Fewer players',
                    onPressed: _maxPlayers > minPlayers ? () => setState(() => _maxPlayers--) : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '$_maxPlayers',
                      key: const Key('create-players'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const Key('create-players-plus'),
                    tooltip: 'More players',
                    onPressed: _maxPlayers < 100 ? () => setState(() => _maxPlayers++) : null,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  key: const Key('create-error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('create-submit'),
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(editing == null ? 'Create game' : 'Save changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
