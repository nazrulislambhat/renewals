import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../core/config.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import 'brand_mark.dart';
import 'items_page.dart';
import 'fit_width.dart';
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
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              store,
              session,
              reminders,
              store.appearance,
            ]),
            builder: (context, _) => _list(context),
          ),
        ),
      ),
    ),
  );

  Widget _list(BuildContext context) {
    final c = context.colors;
    final user = session.user;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        const PageTitle('Settings'),
        if (user != null)
          _Row(
            title: user.email ?? 'Signed in',
            subtitle: store.syncing
                ? 'Syncing…'
                : store.syncFailed
                ? "Couldn't sync. Your changes are safe on this phone."
                : store.refused.isNotEmpty
                ? '${store.refused.length} couldn’t be saved to your account'
                : 'Synced. Sign in on another phone to see the same items.',
            trailing: IconButton(
              tooltip: 'Sync now',
              icon: const Icon(Icons.sync),
              onPressed: store.syncing ? null : store.sync,
            ),
          )
        else if (Config.hasBackend)
          _Row(
            title: 'Not signed in',
            subtitle:
                'Items are only on this phone. Sign in to keep them safe '
                'and see them on other phones.',
            trailing: const Text(
              'Sign in',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            onTap: () => _leave(context, session.goToSignIn),
          )
        else
          const _Row(
            title: 'On this phone only',
            subtitle: "Accounts aren't connected in this build.",
          ),
        const SectionTitle('Reminders'),
        _Row(
          title: 'Notifications',
          subtitle: reminders.allowed
              ? null
              : 'Off. If tapping does nothing, turn them on for this app in '
                    "your phone's settings.",
          trailing: _State(on: reminders.allowed),
          onTap: reminders.allowed ? null : reminders.askPermission,
        ),
        _Row(
          title: 'Exact timing',
          subtitle: reminders.exact
              ? 'Reminders arrive on the minute'
              : 'Reminders may arrive late. Tap to allow exact timing.',
          trailing: _State(on: reminders.exact),
          onTap: reminders.exact ? null : reminders.askExact,
        ),
        _Row(
          title: 'Send a test reminder',
          subtitle: reminders.allowed
              ? 'See that it reaches you'
              : 'Turn on notifications first',
          trailing: Icon(Icons.chevron_right, color: c.muted),
          onTap: reminders.allowed ? reminders.test : null,
        ),
        const SectionTitle('App'),
        _Row(
          title: 'Currency',
          subtitle: 'Changes the sign, not the prices',
          trailing: _Choice(
            value: store.currency,
            onChanged: store.setCurrency,
            options: {
              for (final x in Currency.values)
                x: '${x.symbol}  ${x.name.toUpperCase()}',
            },
          ),
        ),
        _Row(
          title: 'Appearance',
          trailing: _Choice(
            value: store.appearance.value,
            onChanged: store.setAppearance,
            options: const {
              ThemeMode.system: 'Match phone',
              ThemeMode.light: 'Light',
              ThemeMode.dark: 'Dark',
            },
          ),
        ),
        if (user != null) ...[
          const SectionTitle('Account'),
          _Row(
            title: 'Sign out',
            onTap: () async {
              // Give anything still waiting one more chance to get out.
              if (store.hasUnsynced) await store.sync();
              if (!context.mounted) return;
              final ok = await _confirm(
                context,
                title: 'Sign out?',
                body: store.hasUnsynced
                    ? "Some changes haven't synced yet and will be lost. "
                          'Reminders on this phone will stop.'
                    : 'Your renewals stay in your account. Reminders on this '
                          'phone will stop.',
                action: 'Sign out',
              );
              if (ok && context.mounted) {
                await _leave(context, session.signOut);
              }
            },
          ),
          _Row(
            title: 'Delete account',
            danger: true,
            onTap: () async {
              final ok = await _confirm(
                context,
                title: 'Delete your account?',
                body:
                    'Your account and every renewal in it are erased. This '
                    "can't be undone.",
                action: 'Delete',
              );
              if (ok && context.mounted) {
                await _leave(context, session.deleteAccount);
              }
            },
          ),
        ],
        const SizedBox(height: 36),
        const Center(child: BrandMark(size: 48)),
        const SizedBox(height: 8),
        const Center(child: BrandName(size: 22)),
        const SizedBox(height: 8),
        Text(
          'A StackNothing product',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: c.muted),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.danger = false,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: danger ? c.red : c.ink,
                      ),
                    ),
                    if (subtitle case final text?)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          text,
                          style: TextStyle(fontSize: 14, color: c.muted),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing case final widget?) ...[
                const SizedBox(width: 14),
                FitWidth(child: widget),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows whether Android allows something. It isn't a switch, because only
/// Android's own screens can turn it off again.
class _State extends StatelessWidget {
  const _State({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: on ? c.chip : c.button,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        on ? 'On' : 'Turn on',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: on ? c.ink : c.onButton,
        ),
      ),
    );
  }
}

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButton<T>(
    value: value,
    underline: const SizedBox.shrink(),
    borderRadius: BorderRadius.circular(16),
    dropdownColor: context.colors.paper,
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
    items: [
      for (final e in options.entries)
        DropdownMenuItem(value: e.key, child: Text(e.value)),
    ],
  );
}
