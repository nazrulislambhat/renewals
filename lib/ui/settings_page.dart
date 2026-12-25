import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../core/config.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../services/reminder_style.dart';
import '../services/reminders.dart';
import '../services/updater.dart';
import 'days/parts.dart';
import 'items_page.dart';
import 'links.dart';
import 'setting_row.dart';
import 'top_nav.dart';
import 'sound_page.dart';
import 'theme.dart';
import 'update_sheet.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.store,
    required this.session,
    required this.reminders,
    required this.today,
    this.updater,
  });

  final AppStore store;
  final AppSession session;
  final Reminders reminders;
  final DateTime today;
  final Updater? updater;

  static const _modes = {
    ThemeMode.system: kIsWeb ? 'Match device' : 'Match phone',
    ThemeMode.light: 'Light',
    ThemeMode.dark: 'Dark',
  };

  static const _stopping = kIsWeb
      ? 'Your other devices stay signed in.'
      : 'Reminders on this phone will stop.';

  static const _version = Config.build == 0
      ? 'Version ${Config.version}'
      : 'Version ${Config.version}, build ${Config.build}';

  TimeOfDay get _usual => TimeOfDay(
    hour: reminders.style.usualMinute ~/ 60,
    minute: reminders.style.usualMinute % 60,
  );

  Future<void> _pickTime(BuildContext context) async {
    final t = await showTimePicker(
      context: context,
      initialTime: _usual,
      helpText: 'New items start with this time',
    );
    if (t == null) return;
    await reminders.setStyle(
      reminders.style.copyWith(usualMinute: t.hour * 60 + t.minute),
    );
  }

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

  Future<void> _update(BuildContext context, Updater u) async {
    final messenger = ScaffoldMessenger.of(context);
    final answered = u.available != null || await u.check(now: true);
    if (!context.mounted) return;
    if (u.available != null) return showUpdate(context, u);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          answered
              ? 'You have the latest version.'
              : "Couldn't check. Try again when you're online.",
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = ListenableBuilder(
      listenable: Listenable.merge([
        store,
        session,
        reminders,
        store.appearance,
        ?updater,
      ]),
      builder: (context, _) => _list(context),
    );
    return isWide(context) ? _wide(context, list) : DaysFrame(body: list);
  }

  Widget _wide(BuildContext context, Widget list) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: columnWidth(context)),
          child: list,
        ),
      ),
    ),
  );

  List<Widget> _phoneReminders(BuildContext context) => [
    SwitchRow(
      title: 'Notifications',
      subtitle: reminders.active
          ? null
          : reminders.style.on
          ? 'Blocked by your phone. Tap to allow them.'
          : 'Off. No reminders will arrive.',
      on: reminders.active,
      onChanged: reminders.turn,
    ),
    // Only worth a line when it needs doing.
    if (reminders.active && !reminders.exact)
      SettingRow(
        title: 'Reminders may arrive late',
        subtitle: 'Let TickPocket use exact times',
        trailing: const Text(
          'Allow',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        onTap: reminders.askExact,
      ),
    SettingRow(
      title: 'Sound and lock screen',
      value: reminders.style.tone == Tone.phone
          ? "Phone's own"
          : reminders.style.tone.label,
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) =>
              SoundPage(store: store, reminders: reminders, today: today),
        ),
      ),
    ),
  ];

  Widget _list(BuildContext context) {
    final c = context.colors;
    final user = session.user;
    return ListView(
      padding: isWide(context)
          ? const EdgeInsets.fromLTRB(20, 14, 20, 24)
          : const EdgeInsets.fromLTRB(24, 10, 24, 24),
      children: [
        if (isWide(context))
          const PageTitle('Settings')
        else
          const BigTitle('Settings'),
        SizedBox(height: isWide(context) ? 6 : 14),
        if (user != null)
          SettingRow(
            title: user.email ?? 'Signed in',
            subtitle: store.syncing
                ? 'Syncing…'
                : store.syncFailed
                ? "Couldn't sync. Your changes are safe on $thisDevice."
                : store.refused.isNotEmpty
                ? '${store.refused.length} couldn’t be saved to your account'
                : 'Synced to your account',
            trailing: IconButton(
              tooltip: 'Sync now',
              icon: const Icon(Icons.sync),
              onPressed: store.syncing ? null : store.sync,
            ),
          )
        else if (Config.hasBackend)
          SettingRow(
            title: 'Not signed in',
            subtitle: 'Items are only on this phone',
            trailing: const Text(
              'Sign in',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            onTap: () => _leave(context, session.goToSignIn),
          )
        else
          const SettingRow(
            title: 'On this phone only',
            subtitle: "Accounts aren't connected in this build.",
          ),
        const SectionTitle('Reminders'),
        if (kIsWeb)
          const SettingRow(
            title: 'Reminders come from the Android app',
            subtitle: 'Sign in there with the same account to get them',
          )
        else
          ..._phoneReminders(context),
        SettingRow(
          title: 'Usual time',
          value: _usual.format(context),
          onTap: () => _pickTime(context),
        ),
        if (!kIsWeb)
          SwitchRow(
            title: 'Hide prices',
            subtitle: 'In notifications and on the lock screen',
            on: reminders.style.hidePrices,
            onChanged: (on) =>
                reminders.setStyle(reminders.style.copyWith(hidePrices: on)),
          ),
        const SectionTitle('App'),
        SettingRow(
          title: 'Currency',
          value: store.currency.label,
          onTap: () async {
            final x = await pickOne(
              context,
              title: 'Currency',
              value: store.currency,
              options: {
                for (final x in Currency.values) x: '${x.label}, ${x.symbol}',
              },
            );
            if (x != null) await store.setCurrency(x);
          },
        ),
        SettingRow(
          title: 'Appearance',
          value: _modes[store.appearance.value],
          onTap: () async {
            final x = await pickOne(
              context,
              title: 'Appearance',
              value: store.appearance.value,
              options: _modes,
            );
            if (x != null) await store.setAppearance(x);
          },
        ),
        if (updater case final u?)
          SettingRow(
            title: 'Updates',
            value: u.available == null ? 'Check now' : null,
            trailing: u.available == null
                ? null
                : Text(
                    'Get ${u.available!.version}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            onTap: () => _update(context, u),
          ),
        SettingRow(title: "What's new", onTap: () => showWhatsNew(context)),
        if (user != null) ...[
          const SectionTitle('Account'),
          SettingRow(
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
                          '$_stopping'
                    : 'Your renewals stay in your account. $_stopping',
                action: 'Sign out',
              );
              if (ok && context.mounted) {
                await _leave(context, session.signOut);
              }
            },
          ),
          SettingRow(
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
        const SectionTitle('About'),
        for (final (title, page) in const [
          ('Help', supportPage),
          ('Privacy policy', privacyPage),
          ('Terms of use', termsPage),
        ])
          SettingRow(title: title, onTap: () => openPage(context, page)),
        const SizedBox(height: 28),
        Text(
          'TickPocket is a StackNothing product\n$_version',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, height: 1.5, color: c.muted),
        ),
      ],
    );
  }
}
