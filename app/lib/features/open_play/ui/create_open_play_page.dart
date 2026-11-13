import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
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
      builder: _pickerTheme,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: _pickerTheme,
    );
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

  /// The date and time pickers in the dark colours of the page.
  Widget _pickerTheme(BuildContext context, Widget? child) => Theme(
    data: ThemeData(
      useMaterial3: true,
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      colorScheme: const ColorScheme.dark(
        primary: SportifyColors.lime,
        onPrimary: SportifyColors.navy,
        surface: _card,
        onSurface: _cream,
      ),
      dialogTheme: const DialogThemeData(backgroundColor: _card),
    ),
    child: child!,
  );

  InputDecoration _decoration({String? hint, Widget? suffix}) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: 1.5),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: _cream.withValues(alpha: 0.35), fontSize: 14, fontWeight: FontWeight.w400),
      filled: true,
      fillColor: const Color(0x73000F26),
      counterText: '',
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: border(Colors.white.withValues(alpha: 0.10)),
      enabledBorder: border(Colors.white.withValues(alpha: 0.10)),
      disabledBorder: border(Colors.white.withValues(alpha: 0.06)),
      focusedBorder: border(SportifyColors.lime.withValues(alpha: 0.6)),
      errorBorder: border(const Color(0xFFEF4444).withValues(alpha: 0.6)),
      focusedErrorBorder: border(const Color(0xFFEF4444)),
      errorStyle: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12, fontWeight: FontWeight.w500),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sports = ref.watch(sportsProvider).value ?? const [];
    final editing = widget.editing;
    // Players already in cannot be squeezed out, so the capacity stops there.
    final minPlayers = editing?.players ?? 2;
    final media = MediaQuery.of(context);

    const fieldText = TextStyle(color: _cream, fontSize: 14, fontWeight: FontWeight.w600);

    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: Scaffold(
        backgroundColor: SportifyColors.navy,
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(18, math.max(media.padding.top - 4, 40), 18, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    button: true,
                    label: 'Back',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.07),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      child: InkWell(
                        key: const Key('create-back'),
                        onTap: () => Navigator.of(context).maybePop(),
                        borderRadius: BorderRadius.circular(12),
                        child: const SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(Icons.chevron_left, size: 22, color: _cream),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    header: true,
                    child: Text(
                      editing == null ? 'Create Open Play' : 'Edit Open Play',
                      style: const TextStyle(
                        color: _cream,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      editing == null
                          ? 'Set up a new session and invite others to join.'
                          : 'Change the details of your session.',
                      style: TextStyle(color: _cream.withValues(alpha: 0.45), fontSize: 12.5),
                    ),
                  ),
                  Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
                ],
              ),
            ),
            Expanded(
              child: Form(
                key: _form,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 40 + media.padding.bottom),
                  children: [
                    _Section(
                      title: 'Session info',
                      children: [
                        _Label('Title'),
                        TextFormField(
                          key: const Key('create-title'),
                          controller: _title,
                          maxLength: 60,
                          style: fieldText,
                          cursorColor: SportifyColors.lime,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _decoration(hint: 'e.g. Morning Badminton'),
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Give the game a title.' : null,
                        ),
                        const SizedBox(height: 16),
                        _Label('Sport'),
                        DropdownButtonFormField<String>(
                          key: const Key('create-sport'),
                          // Not in the list yet while the sports load; asking for a value that is not an item would fail.
                          initialValue: sports.any((s) => s.slug == _sport) ? _sport : null,
                          dropdownColor: _card,
                          style: fieldText,
                          iconEnabledColor: _cream.withValues(alpha: 0.7),
                          iconDisabledColor: _cream.withValues(alpha: 0.3),
                          hint: Text('Choose sport', style: fieldText.copyWith(color: _cream.withValues(alpha: 0.35))),
                          decoration: _decoration(),
                          items: [for (final s in sports) DropdownMenuItem(value: s.slug, child: Text(s.name))],
                          // People joined a game of this sport, so it cannot change.
                          onChanged: editing == null ? (v) => setState(() => _sport = v) : null,
                          validator: (v) => editing == null && v == null ? 'Choose a sport.' : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _Section(
                      title: 'Location & time',
                      children: [
                        _Label('Venue'),
                        TextFormField(
                          key: const Key('create-venue'),
                          controller: _venue,
                          maxLength: 80,
                          style: fieldText,
                          cursorColor: SportifyColors.lime,
                          textCapitalization: TextCapitalization.words,
                          decoration: _decoration(hint: 'e.g. GOR Senayan'),
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Say where the game is.' : null,
                        ),
                        const SizedBox(height: 16),
                        _Label('Date & time'),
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
                              InkWell(
                                key: const Key('create-when-pick'),
                                onTap: () => _pickStart(field),
                                borderRadius: BorderRadius.circular(12),
                                child: InputDecorator(
                                  decoration: _decoration(
                                    suffix: Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18,
                                      color: _cream.withValues(alpha: 0.7),
                                    ),
                                  ).copyWith(errorText: field.errorText),
                                  child: Text(
                                    field.value == null ? 'Date and time' : formatStart(field.value!),
                                    style: field.value == null
                                        ? fieldText.copyWith(color: _cream.withValues(alpha: 0.35))
                                        : fieldText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _Section(
                      title: 'Settings',
                      children: [
                        _Label('Max players (including you)'),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: const Color(0x73000F26),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.10), width: 1.5),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                key: const Key('create-players-minus'),
                                tooltip: 'Fewer players',
                                color: SportifyColors.lime,
                                disabledColor: _cream.withValues(alpha: 0.25),
                                onPressed: _maxPlayers > minPlayers ? () => setState(() => _maxPlayers--) : null,
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Expanded(
                                child: Text(
                                  '$_maxPlayers',
                                  key: const Key('create-players'),
                                  textAlign: TextAlign.center,
                                  style: fieldText.copyWith(fontSize: 16),
                                ),
                              ),
                              IconButton(
                                key: const Key('create-players-plus'),
                                tooltip: 'More players',
                                color: SportifyColors.lime,
                                disabledColor: _cream.withValues(alpha: 0.25),
                                onPressed: _maxPlayers < 100 ? () => setState(() => _maxPlayers++) : null,
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.28)),
                        ),
                        child: Text(
                          _error!,
                          key: const Key('create-error'),
                          style: const TextStyle(
                            color: _cream,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: _saving
                              ? [
                                  SportifyColors.green.withValues(alpha: 0.5),
                                  SportifyColors.darkGreen.withValues(alpha: 0.5),
                                ]
                              : const [SportifyColors.green, SportifyColors.darkGreen],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: SportifyColors.darkGreen.withValues(alpha: 0.40),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: FilledButton(
                        key: const Key('create-submit'),
                        onPressed: _saving ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          disabledBackgroundColor: Colors.transparent,
                          foregroundColor: _cream,
                          disabledForegroundColor: _cream,
                          shadowColor: Colors.transparent,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.2),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: _cream),
                              )
                            : Text(editing == null ? 'Create Session' : 'Save changes'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _card = Color(0xFF0D2A4A);
const _cream = SportifyColors.cream;

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
      boxShadow: const [BoxShadow(color: Color(0x3D000000), blurRadius: 14, offset: Offset(0, 4))],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              color: _cream.withValues(alpha: 0.55),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ),
        ...children,
      ],
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        color: _cream.withValues(alpha: 0.58),
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      ),
    ),
  );
}
