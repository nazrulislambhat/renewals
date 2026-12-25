import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/config.dart';
import '../ui/brand_mark.dart';
import '../ui/days/parts.dart';
import '../ui/links.dart';
import '../ui/theme.dart';
import '../ui/top_nav.dart' show isWide;
import 'session.dart';

enum _Mode { signIn, signUp, reset }

class SignInPage extends StatefulWidget {
  const SignInPage({super.key, required this.session});
  final AppSession session;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  _Mode _mode = _Mode.signIn;

  /// On a phone, the first page only asks how to sign in.
  bool _byEmail = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _error = _notice = null;
    });
    try {
      final notice = await action();
      if (mounted) setState(() => _notice = notice);
    } catch (e) {
      if (mounted) setState(() => _error = authMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (_busy || !_form.currentState!.validate()) return;
    final email = _email.text.trim();
    _run(() async {
      switch (_mode) {
        case _Mode.signIn:
          await widget.session.signIn(email, _password.text);
          return null;
        case _Mode.signUp:
          final confirm = await widget.session.signUp(email, _password.text);
          return confirm
              ? 'Almost there. Open the link we sent to $email ${kIsWeb ? 'in' : 'on'} $thisDevice.'
              : null;
        case _Mode.reset:
          await widget.session.sendReset(email);
          return 'If $email has an account, a reset link is on its way. '
              'Open it ${kIsWeb ? 'in' : 'on'} $thisDevice.';
      }
    });
  }

  void _switch(_Mode m) => setState(() {
    _mode = m;
    _error = _notice = null;
  });

  Widget _google() => OutlinedButton(
    // White in both themes, as Google's mark needs.
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: const Color(0xFF1F1F1F),
    ),
    onPressed: _busy
        ? null
        : () => _run(() async {
            await widget.session.signInWithGoogle();
            return null;
          }),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/logos/color/google.png',
          width: 28,
          height: 28,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 8),
        const Flexible(child: Text('Continue with Google')),
      ],
    ),
  );

  Widget _agree(BuildContext context) => Column(
    children: [
      Text(
        'By continuing, you agree to the terms and the privacy policy.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: context.colors.muted),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: () => openPage(context, termsPage),
            child: const Text('Terms'),
          ),
          TextButton(
            onPressed: () => openPage(context, privacyPage),
            child: const Text('Privacy policy'),
          ),
        ],
      ),
    ],
  );

  Widget _welcome(BuildContext context) => AnnotatedRegion(
    value: barsOn(context.colors.background),
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: daysWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: BrandMark(size: 56),
                      ),
                      const SizedBox(height: 22),
                      const BigTitle('Same list on every device', size: 58),
                      const SizedBox(height: 20),
                      const Text(
                        'Sign in and your list is on your phone, your tablet '
                        'and your computer. If you lose a phone, you keep the '
                        'list.',
                        style: TextStyle(fontSize: 18, height: 1.45),
                      ),
                      if (_error != null)
                        _Message(_error!, color: context.colors.red),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (Config.googleSignIn) ...[
                        _google(),
                        const SizedBox(height: 10),
                      ],
                      OutlinedButton(
                        onPressed: () => setState(() => _byEmail = true),
                        child: const Text('Use my email'),
                      ),
                      if (!kIsWeb)
                        LineButton(
                          'Not now',
                          onPressed: _busy
                              ? null
                              : widget.session.continueAsGuest,
                        ),
                      const SizedBox(height: 6),
                      _agree(context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final phone = !isWide(context);
    if (phone && !_byEmail) return _welcome(context);
    return PopScope(
      canPop: !phone,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _byEmail = false);
      },
      child: _emailForm(context, phone),
    );
  }

  Widget _emailForm(BuildContext context, bool phone) {
    final c = context.colors;
    final (title, action) = switch (_mode) {
      _Mode.signIn => ('Sign in', 'Sign in'),
      _Mode.signUp => ('Create your account', 'Create account'),
      _Mode.reset => ('Reset your password', 'Send reset link'),
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: BrandMark(size: 72),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Never miss a renewal. Subscriptions, bills, domains and '
                        'recurring payments, all in one pocket.',
                        style: TextStyle(fontSize: 15, color: c.muted),
                      ),
                      const SizedBox(height: 28),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: _mode == _Mode.reset
                            ? TextInputAction.done
                            : TextInputAction.next,
                        autocorrect: false,
                        decoration: const InputDecoration(labelText: 'Email'),
                        validator: (v) =>
                            RegExp(r'^\S+@\S+\.\S+$').hasMatch((v ?? '').trim())
                            ? null
                            : 'Enter your email address',
                        onFieldSubmitted: (_) {
                          if (_mode == _Mode.reset) _submit();
                        },
                      ),
                      if (_mode != _Mode.reset) ...[
                        const SizedBox(height: 12),
                        PasswordField(
                          controller: _password,
                          isNew: _mode == _Mode.signUp,
                          onSubmitted: _submit,
                        ),
                      ],
                      if (_error != null) _Message(_error!, color: c.red),
                      if (_notice != null) _Message(_notice!, color: c.paid),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(_busy ? 'One moment…' : action),
                      ),
                      if (Config.googleSignIn &&
                          !phone &&
                          _mode != _Mode.reset) ...[
                        const SizedBox(height: 10),
                        _google(),
                      ],
                      const SizedBox(height: 12),
                      if (_mode == _Mode.signIn) ...[
                        TextButton(
                          onPressed: () => _switch(_Mode.reset),
                          child: const Text('Forgot password?'),
                        ),
                        TextButton(
                          onPressed: () => _switch(_Mode.signUp),
                          child: const Text('New here? Create an account'),
                        ),
                      ] else
                        TextButton(
                          onPressed: () => _switch(_Mode.signIn),
                          child: const Text('Back to sign in'),
                        ),
                      if (phone)
                        TextButton(
                          onPressed: () => setState(() => _byEmail = false),
                          child: const Text('Other ways to sign in'),
                        ),
                      if (!kIsWeb && !phone) ...[
                        const Divider(height: 32),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : widget.session.continueAsGuest,
                          child: const Text('Use without an account'),
                        ),
                        Text(
                          'Everything stays on this phone. You can sign in later '
                          'and bring it with you.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: c.muted),
                        ),
                      ],
                      if (_mode != _Mode.reset) ...[
                        const SizedBox(height: 20),
                        _agree(context),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Semantics(
      liveRegion: true,
      child: Text(text, style: TextStyle(color: color, fontSize: 14)),
    ),
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.isNew,
    required this.onSubmitted,
  });
  final TextEditingController controller;
  final bool isNew;
  final VoidCallback onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _hidden,
    autofillHints: [
      widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
    ],
    textInputAction: TextInputAction.done,
    decoration: InputDecoration(
      labelText: 'Password',
      helperText: widget.isNew ? 'At least 8 characters' : null,
      suffixIcon: IconButton(
        tooltip: _hidden ? 'Show password' : 'Hide password',
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    ),
    validator: (v) {
      if ((v ?? '').isEmpty) return 'Enter your password';
      if (widget.isNew && v!.length < 8) return 'Use at least 8 characters';
      return null;
    },
    onFieldSubmitted: (_) => widget.onSubmitted(),
  );
}

class NewPasswordPage extends StatefulWidget {
  const NewPasswordPage({super.key, required this.session});
  final AppSession session;

  @override
  State<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends State<NewPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.setPassword(_password.text);
    } catch (e) {
      if (mounted) setState(() => _error = authMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Choose a new password')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Form(
          key: _form,
          child: PasswordField(
            controller: _password,
            isNew: true,
            onSubmitted: _submit,
          ),
        ),
        if (_error != null) _Message(_error!, color: context.colors.red),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Saving…' : 'Save password'),
        ),
      ],
    ),
  );
}
