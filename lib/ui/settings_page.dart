import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../core/config.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'brand_mark.dart';
import 'theme.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.store,
    required this.session,
    required this.reminders,
  });

  final AppStore store;
  final AppSession session;
  final Reminders reminders;

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _leave(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      navigator.popUntil((r) => r.isFirst);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(authMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListenableBuilder(
      listenable: Listenable.merge([store, session, reminders]),
      builder: (context, _) {
        final c = context.colors;
        final user = session.user;
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            const _Section('Reminders'),
            ListTile(
              title: const Text('Notifications'),
              subtitle: Text(
                reminders.allowed
                    ? 'On'
                    : 'Off. If tapping does nothing, turn them on for this '
                          "app in your phone's settings.",
              ),
              trailing: reminders.allowed
                  ? Icon(Icons.check_circle, color: c.paid)
                  : const Icon(Icons.chevron_right),
              onTap: reminders.allowed ? null : reminders.askPermission,
            ),
            ListTile(
              title: const Text('Exact timing'),
              subtitle: Text(
                reminders.exact
                    ? 'Reminders arrive on the minute'
                    : 'Reminders may arrive late. Tap to allow exact timing.',
              ),
              trailing: reminders.exact
                  ? Icon(Icons.check_circle, color: c.paid)
                  : const Icon(Icons.chevron_right),
              onTap: reminders.exact ? null : reminders.askExact,
            ),
            ListTile(
              title: const Text('Send a test notification'),
              enabled: reminders.allowed,
              onTap: reminders.test,
            ),
            const _Section('Display'),
            ListTile(
              title: const Text('Currency'),
              subtitle: const Text('Changes the symbol. Prices stay as typed.'),
              trailing: DropdownButton<Currency>(
                value: store.currency,
                underline: const SizedBox.shrink(),
                onChanged: (v) {
                  if (v != null) store.setCurrency(v);
                },
                items: [
                  for (final x in Currency.values)
                    DropdownMenuItem(
                      value: x,
                      child: Text('${x.symbol}  ${x.name.toUpperCase()}'),
                    ),
                ],
              ),
            ),
            const _Section('Account'),
            if (user != null) ...[
              ListTile(
                title: Text(user.email ?? 'Signed in'),
                subtitle: Text(
                  store.syncing
                      ? 'Syncing…'
                      : store.syncFailed
                      ? "Couldn't sync. Your changes are safe on this phone."
                      : 'Synced',
                ),
                trailing: IconButton(
                  tooltip: 'Sync now',
                  icon: const Icon(Icons.sync),
                  onPressed: store.syncing ? null : store.sync,
                ),
              ),
              ListTile(
                title: const Text('Sign out'),
                onTap: () async {
                  final ok = await _confirm(
                    context,
                    title: 'Sign out?',
                    body: store.hasUnsynced
                        ? "Some changes haven't synced yet and will be lost. "
                              'Reminders on this phone will stop.'
                        : 'Your renewals stay in your account. Reminders on '
                              'this phone will stop.',
                    action: 'Sign out',
                  );
                  if (ok && context.mounted) {
                    await _leave(context, session.signOut);
                  }
                },
              ),
              ListTile(
                title: const Text(
                  'Delete account',
                  style: TextStyle(color: Color(0xFFDC2626)),
                ),
                onTap: () async {
                  final ok = await _confirm(
                    context,
                    title: 'Delete your account?',
                    body:
                        'Your account and every renewal in it are erased. '
                        "This can't be undone.",
                    action: 'Delete',
                  );
                  if (ok && context.mounted) {
                    await _leave(context, session.deleteAccount);
                  }
                },
              ),
            ] else if (Config.hasBackend)
              ListTile(
                title: const Text('Sign in or create an account'),
                subtitle: const Text(
                  'Back up your renewals and see them on another phone',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _leave(context, session.goToSignIn),
              )
            else
              const ListTile(
                title: Text('On this phone only'),
                subtitle: Text("Accounts aren't connected in this build."),
              ),
            const SizedBox(height: 32),
            const Center(child: BrandMark(size: 44)),
            const SizedBox(height: 10),
            const Center(child: BrandName(size: 22)),
            const SizedBox(height: 6),
            Text(
              'Product by StackNothing',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.muted),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: context.colors.muted,
        ),
      ),
    ),
  );
}
