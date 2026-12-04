import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../main.dart';
import '../widgets/common.dart';

/// Shared frame for the signed-out pages: logo, title, a card with the form.
class _AuthFrame extends StatelessWidget {
  const _AuthFrame({required this.title, required this.subtitle, required this.children, this.footer});
  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const AppLogo(),
                const SizedBox(height: 28),
                Text(title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: AutofillGroup(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
                  ),
                ),
                if (footer != null) ...[const SizedBox(height: 16), footer!],
                const SizedBox(height: 24),
                const PrivacyLink(),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Runs an async form action with a busy flag and an inline error message.
mixin _FormAction<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool busy = false;
  String? error;

  Future<void> run(Future<void> Function() action) async {
    if (busy || !(formKey.currentState?.validate() ?? false)) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

String? _required(String? v, String what) => (v == null || v.trim().isEmpty) ? 'Enter your $what' : null;

String? _newPassword(String? v) {
  if (v == null || v.length < 10) return 'At least 10 characters';
  if (v.length > 72) return 'At most 72 characters';
  return null;
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with _FormAction {
  final _login = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() => run(() => SessionScope.of(context).login(_login.text.trim(), _password.text));

  @override
  Widget build(BuildContext context) {
    return _AuthFrame(
      title: 'Welcome back',
      subtitle: 'Log in to see the health data from your watch.',
      footer: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('New here?'),
        TextButton(onPressed: () => context.go('/signup'), child: const Text('Create an account')),
      ]),
      children: [
        Form(
          key: formKey,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
              controller: _login,
              decoration: const InputDecoration(labelText: 'Username or email', prefixIcon: Icon(Icons.person_outline)),
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (v) => _required(v, 'username or email'),
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _password,
              label: 'Password',
              autofill: AutofillHints.password,
              onSubmitted: (_) => _submit(),
              validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => context.go('/forgot'), child: const Text('Forgot password?')),
            ),
            if (error != null) ErrorBanner(error!),
            const SizedBox(height: 8),
            BusyButton(busy: busy, onPressed: _submit, label: 'Log in'),
          ]),
        ),
      ],
    );
  }
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> with _FormAction {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    for (final c in [_username, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() => run(() async {
        await SessionScope.of(context).signup(_username.text.trim(), _email.text.trim(), _password.text);
        if (mounted) context.go('/devices?welcome=1');
      });

  @override
  Widget build(BuildContext context) {
    return _AuthFrame(
      title: 'Create your account',
      subtitle: 'Then pair your watch to start syncing.',
      footer: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('Already have an account?'),
        TextButton(onPressed: () => context.go('/login'), child: const Text('Log in')),
      ]),
      children: [
        Form(
          key: formKey,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
              controller: _username,
              decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.person_outline)),
              autofillHints: const [AutofillHints.newUsername],
              textInputAction: TextInputAction.next,
              validator: (v) => RegExp(r'^[A-Za-z0-9_.-]{3,32}$').hasMatch(v?.trim() ?? '')
                  ? null
                  : '3–32 letters, numbers, dots, dashes or underscores',
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
              autofillHints: const [AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email',
            ),
            const SizedBox(height: 14),
            PasswordField(controller: _password, label: 'Password', autofill: AutofillHints.newPassword, validator: _newPassword),
            const SizedBox(height: 14),
            PasswordField(
              controller: _confirm,
              label: 'Confirm password',
              autofill: AutofillHints.newPassword,
              onSubmitted: (_) => _submit(),
              validator: (v) => v != _password.text ? "Passwords don't match" : null,
            ),
            const SizedBox(height: 16),
            if (error != null) ErrorBanner(error!),
            const SizedBox(height: 8),
            BusyButton(busy: busy, onPressed: _submit, label: 'Create account'),
          ]),
        ),
      ],
    );
  }
}

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> with _FormAction {
  final _email = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _submit() => run(() async {
        await SessionScope.of(context).api.forgotPassword(_email.text.trim());
        if (mounted) setState(() => _sent = true);
      });

  @override
  Widget build(BuildContext context) {
    return _AuthFrame(
      title: 'Reset your password',
      subtitle: "Enter your account's email and we'll send you a reset link.",
      footer: TextButton(onPressed: () => context.go('/login'), child: const Text('Back to log in')),
      children: [
        if (_sent)
          const InfoBanner(
              icon: Icons.mark_email_read_outlined,
              text: "If an account exists for that email, we've sent a link to reset your password. It expires in 1 hour.")
        else
          Form(
            key: formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: _email,
                decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                autofillHints: const [AutofillHints.email],
                keyboardType: TextInputType.emailAddress,
                onFieldSubmitted: (_) => _submit(),
                validator: (v) => _required(v, 'email'),
              ),
              const SizedBox(height: 16),
              if (error != null) ErrorBanner(error!),
              const SizedBox(height: 8),
              BusyButton(busy: busy, onPressed: _submit, label: 'Send reset link'),
            ]),
          ),
      ],
    );
  }
}

class ResetScreen extends StatefulWidget {
  const ResetScreen({super.key, required this.token});
  final String token;
  @override
  State<ResetScreen> createState() => _ResetScreenState();
}

class _ResetScreenState extends State<ResetScreen> with _FormAction {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late final Future<bool> _valid = widget.token.isEmpty
      ? Future.value(false)
      : SessionScope.of(context).api.resetTokenValid(widget.token).catchError((_) => false);
  bool _done = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() => run(() async {
        await SessionScope.of(context).api.resetPassword(widget.token, _password.text);
        if (mounted) setState(() => _done = true);
      });

  @override
  Widget build(BuildContext context) {
    return _AuthFrame(
      title: 'Choose a new password',
      subtitle: 'This signs you out everywhere else.',
      footer: TextButton(onPressed: () => context.go('/login'), child: const Text('Back to log in')),
      children: [
        FutureBuilder<bool>(
          future: _valid,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
            if (_done) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const InfoBanner(icon: Icons.check_circle_outline, text: 'Password updated. Log in with your new password.'),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => context.go('/login'), child: const Text('Log in')),
              ]);
            }
            if (snap.data != true) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const ErrorBanner('This reset link is invalid or has expired. Request a new one.'),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => context.go('/forgot'), child: const Text('Request a new link')),
              ]);
            }
            return Form(
              key: formKey,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                PasswordField(controller: _password, label: 'New password', autofill: AutofillHints.newPassword, validator: _newPassword),
                const SizedBox(height: 14),
                PasswordField(
                  controller: _confirm,
                  label: 'Confirm new password',
                  autofill: AutofillHints.newPassword,
                  onSubmitted: (_) => _submit(),
                  validator: (v) => v != _password.text ? "Passwords don't match" : null,
                ),
                const SizedBox(height: 16),
                if (error != null) ErrorBanner(error!),
                const SizedBox(height: 8),
                BusyButton(busy: busy, onPressed: _submit, label: 'Set new password'),
              ]),
            );
          },
        ),
      ],
    );
  }
}
