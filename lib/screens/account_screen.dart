import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../main.dart';
import '../widgets/app_shell.dart';
import '../widgets/common.dart';

const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final user = session.user;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          PageBody(
            maxWidth: 720,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Text((user?.username ?? '?').substring(0, 1).toUpperCase(),
                        style: TextStyle(color: theme.colorScheme.onPrimaryContainer, fontWeight: FontWeight.w700)),
                  ),
                  title: Text(user?.username ?? '', style: theme.textTheme.titleMedium),
                  subtitle: Text(user?.email ?? ''),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Column(children: [
                  ListTile(
                    leading: const Icon(Icons.password),
                    title: const Text('Change password'),
                    subtitle: const Text('Signs you out on your other devices'),
                    onTap: () => showDialog(context: context, builder: (_) => const _ChangePasswordDialog()),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.shield_outlined),
                    title: const Text('Privacy policy'),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () => openUrl(privacyUrl(context)),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: const Text('Sign out'),
                    onTap: session.logout,
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
                  title: Text('Delete account', style: TextStyle(color: theme.colorScheme.error)),
                  subtitle: const Text('Permanently deletes your account, paired watches and all health data'),
                  onTap: () => showDialog(context: context, builder: (_) => const _DeleteAccountDialog()),
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Text('Health Tracker $appVersion',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();
  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_current, _new, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SessionScope.of(context).api.changePassword(_current.text, _new.text);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed.')));
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Change password'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PasswordField(
                  controller: _current,
                  label: 'Current password',
                  autofill: AutofillHints.password,
                  validator: (v) => (v ?? '').isEmpty ? 'Enter your current password' : null),
              const SizedBox(height: 12),
              PasswordField(
                  controller: _new,
                  label: 'New password',
                  autofill: AutofillHints.newPassword,
                  validator: (v) => (v ?? '').length < 10 ? 'At least 10 characters' : ((v ?? '').length > 72 ? 'At most 72 characters' : null)),
              const SizedBox(height: 12),
              PasswordField(
                  controller: _confirm,
                  label: 'Confirm new password',
                  autofill: AutofillHints.newPassword,
                  onSubmitted: (_) => _submit(),
                  validator: (v) => v != _new.text ? "Passwords don't match" : null),
              if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _busy ? null : _submit, child: const Text('Change')),
        ],
      );
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();
  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Enter your password to confirm.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = SessionScope.of(context);
    try {
      // On success the session signs out and the router replaces these pages with the login page.
      await session.deleteAccount(_password.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: scheme.error),
      title: const Text('Delete your account?'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('This permanently deletes your account, unpairs your watches and erases all of your health data. '
              'It cannot be undone.'),
          const SizedBox(height: 16),
          PasswordField(controller: _password, label: 'Password', autofill: AutofillHints.password, onSubmitted: (_) => _submit()),
          if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
          onPressed: _busy ? null : _submit,
          child: const Text('Delete everything'),
        ),
      ],
    );
  }
}
