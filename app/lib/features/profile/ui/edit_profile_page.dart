import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../data/models.dart';
import '../state/profile_providers.dart';

/// Change my name and bio. The username is shown but stays as it is.
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key, required this.profile});

  final Profile profile;

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.displayName);
  late final _bio = TextEditingController(text: widget.profile.bio ?? '');
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final bio = _bio.text.trim();
    final error = await saveProfile(ref, displayName: _name.text.trim(), bio: bio.isEmpty ? null : bio);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final profile = widget.profile;

    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: Scaffold(
        backgroundColor: SportifyColors.navy,
        body: Form(
          key: _form,
          child: ListView(
            padding: EdgeInsets.only(bottom: 40 + media.padding.bottom),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(20, math.max(media.padding.top - 4, 40) + 10, 20, 14),
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Back',
                      excludeSemantics: true,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.05),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                        ),
                        child: InkWell(
                          key: const Key('edit-back'),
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
                    const Expanded(
                      child: Text(
                        'Edit Profile',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _cream, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                      ),
                    ),
                    FilledButton(
                      key: const Key('edit-save'),
                      onPressed: _saving ? null : _save,
                      style: FilledButton.styleFrom(
                        fixedSize: const Size.square(38),
                        minimumSize: const Size.square(38),
                        padding: EdgeInsets.zero,
                        backgroundColor: _green.withValues(alpha: 0.12),
                        disabledBackgroundColor: _green.withValues(alpha: 0.06),
                        foregroundColor: _green,
                        disabledForegroundColor: _green,
                        side: BorderSide(color: _green.withValues(alpha: 0.28)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: _green),
                            )
                          : const Icon(Icons.check, size: 20, semanticLabel: 'Save'),
                    ),
                  ],
                ),
              ),
              // The photo is not there yet, so my initial stands in, ringed in green like the picture would be.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                child: Center(
                  child: Container(
                    width: 95,
                    height: 95,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _green,
                      boxShadow: [
                        BoxShadow(color: _green.withValues(alpha: 0.12), spreadRadius: 4),
                        BoxShadow(color: _green.withValues(alpha: 0.05), spreadRadius: 9),
                      ],
                    ),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: SportifyColors.blue,
                        border: Border.all(color: SportifyColors.navy, width: 2.5),
                      ),
                      child: Text(
                        profile.displayName.isEmpty ? '?' : profile.displayName.characters.first.toUpperCase(),
                        style: const TextStyle(color: _cream, fontSize: 38, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: Text(
                  'PROFILE INFO',
                  style: TextStyle(
                    color: _cream.withValues(alpha: 0.35),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    begin: Alignment(-0.34, -1),
                    end: Alignment(0.34, 1),
                    colors: [Color(0xFF133564), Color(0xFF0A2140)],
                  ),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Field(
                      label: 'Display name',
                      child: TextFormField(
                        key: const Key('edit-name'),
                        controller: _name,
                        maxLength: 30,
                        style: _input,
                        cursorColor: SportifyColors.lime,
                        textCapitalization: TextCapitalization.words,
                        decoration: _bare(),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name.' : null,
                      ),
                    ),
                    const _Rule(),
                    _Field(
                      label: 'Username',
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          profile.username,
                          key: const Key('edit-username'),
                          style: _input.copyWith(color: _cream.withValues(alpha: 0.6)),
                        ),
                      ),
                    ),
                    const _Rule(),
                    _Field(
                      label: 'Bio',
                      child: TextFormField(
                        key: const Key('edit-bio'),
                        controller: _bio,
                        maxLength: 150,
                        minLines: 3,
                        maxLines: 5,
                        style: _input,
                        cursorColor: SportifyColors.lime,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _bare(),
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.28)),
                  ),
                  child: Text(
                    _error!,
                    key: const Key('edit-error'),
                    style: const TextStyle(color: _cream, fontSize: 13, fontWeight: FontWeight.w500, height: 1.45),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

const _cream = SportifyColors.cream;
const _green = SportifyColors.green;
const _input = TextStyle(color: _cream, fontSize: 15, fontWeight: FontWeight.w500);

/// A field with no box of its own: it sits in the card, under a small label.
InputDecoration _bare() => const InputDecoration(
  isDense: true,
  counterText: '',
  contentPadding: EdgeInsets.only(top: 4),
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  errorBorder: InputBorder.none,
  focusedErrorBorder: InputBorder.none,
  errorStyle: TextStyle(color: Color(0xFFFCA5A5), fontSize: 12, fontWeight: FontWeight.w500),
);

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: _cream.withValues(alpha: 0.38),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
          ),
        ),
        child,
      ],
    ),
  );
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => Container(height: 1, color: Colors.white.withValues(alpha: 0.07));
}
