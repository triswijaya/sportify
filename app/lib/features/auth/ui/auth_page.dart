import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/brand_background.dart';
import '../../../core/snack.dart';
import '../data/auth_repository.dart';
import '../state/auth_providers.dart';

const _navy = Color(0xFF001F3E);
const _cream = Color(0xFFF6F8EC);
const _lime = Color(0xFFDBE64C);
const _green = Color(0xFF74C465);
final _muted = _cream.withValues(alpha: 0.80);
final _dim = _cream.withValues(alpha: 0.62);
final _border = Colors.white.withValues(alpha: 0.22);

/// Sign in or sign up: a welcome screen first, then the email form in one of two modes.
class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _onForm = false;
  bool _signUp = false;
  bool _showPassword = false;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final controller = ref.read(authControllerProvider.notifier);
    final email = _email.text.trim();
    final password = _password.text;
    _signUp ? controller.signUp(email: email, password: password) : controller.signIn(email: email, password: password);
  }

  void _toggleMode() {
    ref.read(authControllerProvider.notifier).clear();
    setState(() => _signUp = !_signUp);
  }

  void _openForm({required bool signUp}) {
    ref.read(authControllerProvider.notifier).clear();
    setState(() {
      _onForm = true;
      _signUp = signUp;
    });
  }

  void _backToWelcome() {
    ref.read(authControllerProvider.notifier).clear();
    setState(() => _onForm = false);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return PopScope(
      // From the form, back goes to the welcome screen instead of leaving the app.
      canPop: !_onForm,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToWelcome();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _navy,
          body: MediaQuery(
            // Fixed-size buttons and fields: keep their shape when text is enlarged.
            data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
            child: BrandBackground(
              // The bottom is left to the 48 points of padding below the buttons, which clear the home indicator.
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: _onForm ? _form(context) : _welcome(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------------------------------------------
  // Welcome
  // -------------------------------------------------------------------------------------------------------------

  Widget _welcome(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Column(
            children: [
              // The brand fills the space above the buttons and sits in the middle of it.
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: SizedBox(
                  height: (box.maxHeight - 330).clamp(220.0, 2000.0),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [_green.withValues(alpha: 0.10), _green.withValues(alpha: 0)],
                            stops: const [0, 0.65],
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const _Logo(height: 160),
                          const SizedBox(height: 12),
                          // A Wrap: on a narrow screen or in a wide font the second half goes under the first.
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            children: [
                              Text('Move Better.', style: _tagline(_cream.withValues(alpha: 0.88))),
                              Text('Play Together.', style: _tagline(_lime)),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text.rich(
                        TextSpan(
                          text: 'By continuing, you agree to our ',
                          children: [
                            TextSpan(text: 'Terms', style: _link(11.5)),
                            const TextSpan(text: ' and '),
                            TextSpan(text: 'Privacy Policy', style: _link(11.5)),
                            const TextSpan(text: '.'),
                          ],
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _dim, fontSize: 11.5, height: 1.6, shadows: _soft),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _PillButton(
                      key: const Key('continue-email'),
                      label: 'Continue with Email',
                      icon: const Icon(Icons.mail_outline, size: 18, color: _navy),
                      background: _lime,
                      foreground: _navy,
                      shadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 16, offset: Offset(0, 4))],
                      onTap: () => _openForm(signUp: false),
                    ),
                    const SizedBox(height: 12),
                    _googleButton(),
                    // The tap area is 48 tall; the gaps give back what it takes so the text stays where it was.
                    const SizedBox(height: 1.5),
                    InkWell(
                      onTap: () => showNotice(context, 'Opsi lain segera hadir.'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14.5),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'More options',
                              style: TextStyle(
                                color: _muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                shadows: _soft,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(Icons.keyboard_arrow_down, size: 16, color: _muted),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 5.5),
                    _signupRow(
                      question: "Don't have an account?",
                      cta: 'Create Account',
                      chevron: true,
                      onTap: () => _openForm(signUp: true),
                      key: const Key('welcome-signup'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------------------------------------------
  // The email form
  // -------------------------------------------------------------------------------------------------------------

  Widget _form(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final failure = auth.error;
    final info = auth.value;
    final message = failure is AuthFailure
        ? failure.message
        : auth.hasError
        ? 'Something went wrong. Try again.'
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 48),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Semantics(
                  button: true,
                  label: 'Back',
                  excludeSemantics: true,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: _border),
                    ),
                    child: InkWell(
                      key: const Key('back'),
                      onTap: auth.isLoading ? null : _backToWelcome,
                      borderRadius: BorderRadius.circular(12),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(Icons.arrow_back, size: 18, color: _cream),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Center(child: _Logo(height: 96)),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      _signUp ? 'Create account' : 'Welcome Back',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _cream,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        height: 1.08,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _signUp
                        ? 'Join Sportify and start finding games, venues, and new buddies.'
                        : 'Ready to move today?',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 14, height: 1.5),
                  ),
                ],
              ),
            ),
            if (message != null) _Alert(message),
            if (info != null)
              Padding(
                key: const Key('info'),
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  info,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted, fontSize: 13, height: 1.45),
                ),
              ),
            _Field(
              label: 'Email Address',
              child: TextFormField(
                key: const Key('email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                style: _inputText,
                cursorColor: _lime,
                decoration: _decoration('Enter your email', Icons.mail_outline),
                validator: (v) => _emailPattern.hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email',
              ),
            ),
            const SizedBox(height: 16),
            _Field(
              label: 'Password',
              child: TextFormField(
                key: const Key('password'),
                controller: _password,
                obscureText: !_showPassword,
                textInputAction: TextInputAction.done,
                autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                onFieldSubmitted: (_) => auth.isLoading ? null : _submit(),
                style: _inputText,
                cursorColor: _lime,
                decoration: _decoration(
                  _signUp ? 'Create your password' : 'Enter your password',
                  Icons.lock,
                  suffix: IconButton(
                    key: const Key('toggle-password'),
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    onPressed: () => setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 18,
                      color: _muted,
                    ),
                  ),
                ),
                // Same minimum as the server (supabase/config.toml), so the user is told before the request.
                validator: (v) => (v ?? '').length >= 6 ? null : 'Password must be at least 6 characters',
              ),
            ),
            if (!_signUp)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => showNotice(context, 'Reset password segera hadir.'),
                  style: TextButton.styleFrom(foregroundColor: _lime, padding: const EdgeInsets.symmetric(vertical: 8)),
                  child: const Text('Forgot Password?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                ),
              )
            else
              const SizedBox(height: 8),
            const SizedBox(height: 8),
            _PillButton(
              key: const Key('submit'),
              label: _signUp ? 'Sign Up' : 'Log In',
              background: _lime,
              foreground: _navy,
              shadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 16, offset: Offset(0, 4))],
              loading: auth.isLoading,
              onTap: auth.isLoading ? null : _submit,
              centered: true,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                children: [
                  Expanded(child: Container(height: 1, color: _border)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'OR',
                      style: TextStyle(color: _dim, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8),
                    ),
                  ),
                  Expanded(child: Container(height: 1, color: _border)),
                ],
              ),
            ),
            _googleButton(),
            const SizedBox(height: 11.5),
            _signupRow(
              question: _signUp ? 'Already have an account?' : "Don't have an account?",
              cta: _signUp ? 'Log In' : 'Create Account',
              chevron: !_signUp,
              onTap: auth.isLoading ? null : _toggleMode,
              key: const Key('toggle-mode'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 15.5, 8, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shield_outlined, size: 20, color: _green.withValues(alpha: 0.85)),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Your data is safe with us.\nWe never share your information.',
                      style: TextStyle(color: _dim, fontSize: 11.5, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------------------------------------------
  // Pieces
  // -------------------------------------------------------------------------------------------------------------

  Widget _googleButton() => _PillButton(
    key: const Key('google'),
    label: 'Continue with Google',
    icon: const _GoogleMark(),
    background: Colors.white.withValues(alpha: 0.13),
    foreground: _cream,
    border: Colors.white.withValues(alpha: 0.26),
    shadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 10, offset: Offset(0, 2))],
    onTap: () => showNotice(context, 'Masuk dengan Google segera hadir.'),
  );

  Widget _signupRow({
    required String question,
    required String cta,
    required bool chevron,
    required VoidCallback? onTap,
    required Key key,
  }) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Flexible(
        child: Text(
          question,
          style: TextStyle(color: _muted, fontSize: 13, fontWeight: FontWeight.w500, shadows: _soft),
        ),
      ),
      const SizedBox(width: 6),
      InkWell(
        key: key,
        onTap: onTap,
        child: Padding(
          // A 48 tall tap area around the 13 point text.
          padding: const EdgeInsets.symmetric(vertical: 14.5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                cta,
                style: const TextStyle(color: _lime, fontSize: 13, fontWeight: FontWeight.w800, shadows: _soft),
              ),
              if (chevron) ...[const SizedBox(width: 4), const Icon(Icons.chevron_right, size: 14, color: _lime)],
            ],
          ),
        ),
      ),
    ],
  );

  InputDecoration _decoration(String hint, IconData icon, {Widget? suffix}) {
    OutlineInputBorder outline(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: _cream.withValues(alpha: 0.35), fontSize: 14, fontWeight: FontWeight.w400),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.10),
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 16, right: 12),
        child: Icon(icon, size: 16, color: _muted),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 54),
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: outline(_border),
      enabledBorder: outline(_border),
      focusedBorder: outline(_lime.withValues(alpha: 0.60)),
      errorBorder: outline(const Color(0xFFEF4444).withValues(alpha: 0.6)),
      focusedErrorBorder: outline(const Color(0xFFEF4444)),
      errorStyle: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12, fontWeight: FontWeight.w500),
    );
  }
}

const _soft = [Shadow(color: Color(0x73000000), blurRadius: 6, offset: Offset(0, 1))];

const _inputText = TextStyle(color: _cream, fontSize: 14, fontWeight: FontWeight.w500);

TextStyle _tagline(Color color) => TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w600, shadows: _soft);

TextStyle _link(double size) => TextStyle(color: _lime, fontSize: size, fontWeight: FontWeight.w700, shadows: _soft);

/// The mark, at a height. The file is large, so it is decoded at about the size it is shown.
class _Logo extends StatelessWidget {
  const _Logo({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/logo/cream.png',
    height: height,
    cacheHeight: (height * 3).round(),
    fit: BoxFit.contain,
    semanticLabel: 'Sportify',
    errorBuilder: (_, _, _) => Text(
      'SPORTIFY',
      style: TextStyle(color: _cream, fontSize: height / 5, fontWeight: FontWeight.w900, letterSpacing: 3),
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          label.toUpperCase(),
          style: TextStyle(color: _dim, fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.85),
        ),
      ),
      child,
    ],
  );
}

class _Alert extends StatelessWidget {
  const _Alert(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFEF4444).withValues(alpha: 0.13),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.28)),
    ),
    child: Row(
      children: [
        const Icon(Icons.error_outline, size: 16, color: _cream),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: _cream, fontSize: 13, fontWeight: FontWeight.w500, height: 1.45),
          ),
        ),
      ],
    ),
  );
}

/// A pill 56 tall. With an icon the label is centred between two 52 wide slots, as on the welcome screen.
class _PillButton extends StatelessWidget {
  const _PillButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.icon,
    this.border,
    this.shadow = const [],
    this.loading = false,
    this.centered = false,
  });

  final String label;
  final Widget? icon;
  final Color background;
  final Color foreground;
  final Color? border;
  final List<BoxShadow> shadow;
  final bool loading;
  final bool centered;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(color: foreground, fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.05),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border!),
        boxShadow: shadow,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 56,
            child: loading
                ? Center(
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
                    ),
                  )
                : centered
                ? Center(child: text)
                : Row(
                    children: [
                      SizedBox(width: 52, child: Center(child: icon)),
                      Expanded(child: text),
                      const SizedBox(width: 52),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// The four-colour G, drawn rather than shipped as a file: a ring in four arcs and the blue bar.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 21, height: 21, child: CustomPaint(painter: _GooglePainter()));
}

class _GooglePainter extends CustomPainter {
  const _GooglePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 48;
    final center = Offset(24 * unit, 24 * unit);
    final ring = Rect.fromCircle(center: center, radius: 16 * unit);
    final stroke = 8 * unit;
    void arc(double from, double to, Color color) => canvas.drawArc(
      ring,
      from * math.pi / 180,
      (to - from) * math.pi / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color,
    );
    arc(-45, 45, const Color(0xFF1976D2));
    arc(45, 135, const Color(0xFF4CAF50));
    arc(135, 215, const Color(0xFFFFC107));
    arc(215, 315, const Color(0xFFFF3D00));
    canvas.drawRect(Rect.fromLTWH(24 * unit, 20 * unit, 20 * unit, 8 * unit), Paint()..color = const Color(0xFF1976D2));
  }

  @override
  bool shouldRepaint(_GooglePainter oldDelegate) => false;
}
