import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../l10n/app_localizations.dart';
import '../data/auth_repository.dart';

String authErrorText(AppLocalizations l, AuthFailure f) => switch (f) {
  AuthFailure.invalidCredentials => l.authInvalid,
  AuthFailure.notConfirmed => l.authNotConfirmed,
  AuthFailure.rateLimited => l.authRateLimited,
  AuthFailure.offline => l.noConnection,
  AuthFailure.other => l.errorGeneric,
};

enum _Mode { signIn, signUp, reset }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  _Mode _mode = _Mode.signIn;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(AuthRepository) action) async {
    setState(() {
      _busy = true;
      _error = _info = null;
    });
    try {
      await action(ref.read(authRepositoryProvider)!);
    } on AuthFailureException catch (e) {
      if (mounted) setState(() => _error = authErrorText(context.l, e.reason));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final l = context.l;
    final email = _email.text.trim();
    await _run((auth) async {
      switch (_mode) {
        case _Mode.signIn:
          await auth.signIn(email, _password.text);
        case _Mode.signUp:
          if (await auth.signUp(email, _password.text) && mounted) {
            setState(() {
              _info = l.verifyEmail;
              _mode = _Mode.signIn;
            });
          }
        case _Mode.reset:
          await auth.sendPasswordReset(email);
          if (mounted) setState(() => _info = l.resetSent);
      }
    });
  }

  void _switch(_Mode mode) => setState(() {
    _mode = mode;
    _error = _info = null;
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.colors;
    // Nach erfolgreicher Anmeldung, auch über Apple oder Google, schließen.
    ref.listen(accountProvider, (_, next) {
      if (next.value != null && context.mounted) {
        context.canPop() ? context.pop() : context.go('/home');
      }
    });
    final title = switch (_mode) {
      _Mode.signIn => l.signIn,
      _Mode.signUp => l.signUp,
      _Mode.reset => l.forgotPassword,
    };
    return AppScaffold(
      appBar: GlassAppBar(title: Text(title)),
      body: Form(
        key: _form,
        child: AutofillGroup(
          child: PageBody(
            children: [
              for (final (text, icon, color) in [
                if (_error != null) (_error!, Icons.error_rounded, c.critical),
                if (_info != null)
                  (_info!, Icons.mark_email_read_rounded, c.good),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Panel(
                      child: Row(
                        children: [
                          Icon(icon, color: color),
                          const SizedBox(width: 12),
                          Expanded(child: Text(text)),
                        ],
                      ),
                    ),
                  ),
                ),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                decoration: InputDecoration(labelText: l.email),
                validator: (v) =>
                    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch((v ?? '').trim())
                    ? null
                    : l.emailInvalid,
              ),
              if (_mode != _Mode.reset) ...[
                fieldGap,
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  autofillHints: [
                    _mode == _Mode.signUp
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  decoration: InputDecoration(labelText: l.password),
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) => (v ?? '').isEmpty
                      ? l.fieldRequired
                      : _mode == _Mode.signUp && v!.length < 8
                      ? l.passwordTooShort
                      : null,
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_mode == _Mode.reset ? l.sendResetLink : title),
              ),
              const SizedBox(height: 4),
              if (_mode == _Mode.signIn)
                TextButton(
                  onPressed: () => _switch(_Mode.reset),
                  child: Text(l.forgotPassword),
                ),
              TextButton(
                onPressed: () => _switch(
                  _mode == _Mode.signIn ? _Mode.signUp : _Mode.signIn,
                ),
                child: Text(_mode == _Mode.signIn ? l.signUp : l.signIn),
              ),
              if (_mode != _Mode.reset) ...[
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 20),
                for (final (provider, label, icon) in [
                  (SocialProvider.apple, l.continueApple, Icons.apple),
                  (
                    SocialProvider.google,
                    l.continueGoogle,
                    Icons.account_circle_rounded,
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: OutlinedButton.icon(
                      icon: Icon(icon),
                      label: Text(label),
                      onPressed: _busy
                          ? null
                          : () => _run((a) => a.signInWith(provider)),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordState();
}

class _NewPasswordState extends ConsumerState<NewPasswordScreen> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return FormPage(
      title: l.newPassword,
      onSave: () async {
        try {
          await ref
              .read(authRepositoryProvider)!
              .updatePassword(_password.text);
          if (!context.mounted) return;
          showMessage(context, l.passwordChanged);
          context.go('/home');
        } on AuthFailureException catch (e) {
          if (context.mounted) {
            showMessage(context, authErrorText(l, e.reason));
          }
        }
      },
      children: [
        TextFormField(
          controller: _password,
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          decoration: InputDecoration(labelText: l.newPassword),
          validator: (v) => (v ?? '').length < 8 ? l.passwordTooShort : null,
        ),
      ],
    );
  }
}
