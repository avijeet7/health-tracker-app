import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../main.dart';
import '../widgets/app_shell.dart';
import '../widgets/common.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});
  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  Future<List<Device>>? _devices;
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _devices ??= SessionScope.of(context).api.devices();
    if (_notice == null && GoRouterState.of(context).uri.queryParameters['welcome'] == '1') {
      _notice = 'Account created. Open Health Tracker on your watch and enter the code it shows below.';
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _devices = SessionScope.of(context).api.devices());

  Future<void> _claim() async {
    final code = _code.text.replaceAll(' ', '');
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Enter the 6-digit code shown on your watch.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final name = await SessionScope.of(context).api.claimDevice(code);
      _code.clear();
      setState(() => _notice = '$name paired. It will start uploading within a few seconds.');
      // The watch collects its token on its next poll (every few seconds); then it shows up here.
      for (final s in [3, 8, 15]) {
        Future.delayed(Duration(seconds: s), () {
          if (mounted) _reload();
        });
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _revoke(Device d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${d.name}?'),
        content: const Text('The watch stops uploading immediately. Data it already sent stays in your account. '
            'You can pair it again any time.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await SessionScope.of(context).api.revokeDevice(d.id);
      setState(() => _notice = '${d.name} removed. It can no longer upload data.');
      _reload();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final server = SessionScope.of(context).api.serverOrigin;
    return Scaffold(
      appBar: AppBar(title: const Text('Devices')),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            PageBody(
              maxWidth: 720,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_notice != null) ...[
                  InfoBanner(icon: Icons.check_circle_outline, text: _notice!),
                  const SizedBox(height: 16),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('Pair a watch', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text('Open Health Tracker on your Wear OS watch. It shows a 6-digit code: enter it here.',
                          style: TextStyle(color: muted)),
                      const SizedBox(height: 4),
                      SelectableText('Server address for the watch: $server', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                      const SizedBox(height: 16),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: TextField(
                            controller: _code,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                            style: theme.textTheme.titleLarge?.copyWith(letterSpacing: 6),
                            decoration: const InputDecoration(labelText: 'Code', hintText: '123456'),
                            onSubmitted: (_) => _claim(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 56,
                          child: FilledButton(
                            onPressed: _busy ? null : _claim,
                            child: _busy
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                                : const Text('Pair'),
                          ),
                        ),
                      ]),
                      if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
                    ]),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Paired watches', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                FutureBuilder<List<Device>>(
                  future: _devices,
                  builder: (context, snap) {
                    if (snap.hasError) return ErrorBanner(snap.error.toString());
                    if (!snap.hasData) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
                    final devs = snap.data!;
                    if (devs.isEmpty) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text('No watches paired yet.', style: TextStyle(color: muted)),
                        ),
                      );
                    }
                    return Card(
                      child: Column(children: [
                        for (final d in devs)
                          ListTile(
                            leading: const Icon(Icons.watch),
                            title: Text(d.name),
                            subtitle: Text('Paired ${DateFormat('d MMM y').format(d.created)} · '
                                '${d.lastSeen == null ? 'not synced yet' : 'last synced ${timeAgo(d.lastSeen!)}'}'),
                            trailing: IconButton(
                              tooltip: 'Remove',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _revoke(d),
                            ),
                          ),
                      ]),
                    );
                  },
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
