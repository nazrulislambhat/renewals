import 'dart:async';

import 'package:flutter/material.dart';

import '../core/billing.dart';
import '../core/dates.dart';
import '../core/things.dart';
import '../data/store.dart';
import '../services/phone.dart';
import '../services/reminder_style.dart';
import '../services/reminders.dart';
import 'badge.dart';
import 'items_page.dart';
import 'setting_row.dart';
import 'theme.dart';

/// How a reminder looks and sounds, with a preview that follows each choice.
class SoundPage extends StatefulWidget {
  const SoundPage({
    super.key,
    required this.store,
    required this.reminders,
    required this.today,
  });

  final AppStore store;
  final Reminders reminders;
  final DateTime today;

  @override
  State<SoundPage> createState() => _SoundPageState();
}

class _SoundPageState extends State<SoundPage> {
  bool _waiting = false;

  @override
  void dispose() {
    unawaited(Phone.stop());
    super.dispose();
  }

  void _pick(Tone tone) {
    unawaited(tone == Tone.silent ? Phone.stop() : Phone.play(tone.file));
    final r = widget.reminders;
    unawaited(r.setStyle(r.style.copyWith(tone: tone)));
  }

  Future<void> _test({bool locked = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    unawaited(Phone.stop());
    if (!widget.reminders.allowed && !await widget.reminders.askPermission()) {
      await Phone.openSettings();
      return;
    }
    if (locked) {
      setState(() => _waiting = true);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Lock your phone now. It arrives in 10 seconds.'),
        ),
      );
    }
    try {
      await widget.reminders.test(
        wait: locked ? const Duration(seconds: 10) : Duration.zero,
      );
    } catch (e) {
      debugPrint('Test reminder failed: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text("The test reminder couldn't be sent.")),
      );
    }
    if (mounted) setState(() => _waiting = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sound and lock screen')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListenableBuilder(
            listenable: Listenable.merge([widget.reminders, widget.store]),
            builder: (context, _) => _list(context),
          ),
        ),
      ),
    ),
  );

  Widget _list(BuildContext context) {
    final c = context.colors;
    final r = widget.reminders;
    final style = r.style;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        ReminderPreview(store: widget.store, style: style, today: widget.today),
        const SectionTitle('Sound'),
        RadioGroup<Tone>(
          groupValue: style.tone,
          onChanged: (t) {
            if (t != null) _pick(t);
          },
          child: Column(
            children: [
              for (final t in Tone.values)
                _ToneRow(
                  tone: t,
                  chosen: t == style.tone,
                  onTap: () => _pick(t),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            "Tap one to hear it, at your phone's notification volume.",
            style: TextStyle(fontSize: 14, color: c.muted),
          ),
        ),
        const SectionTitle('When it arrives'),
        SwitchRow(
          title: 'Vibrate',
          on: style.vibrate,
          onChanged: (on) => r.setStyle(style.copyWith(vibrate: on)),
        ),
        SwitchRow(
          title: 'Show on the lock screen',
          subtitle: style.lockScreen
              ? 'Readable without unlocking'
              : 'Appears once you unlock',
          on: style.lockScreen,
          onChanged: (on) => r.setStyle(style.copyWith(lockScreen: on)),
        ),
        const SettingRow(
          title: "Android's own settings",
          subtitle: 'Do not disturb, pop-ups and badges',
          onTap: Phone.openSettings,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _waiting ? null : _test,
          child: const Text('Send a test reminder'),
        ),
        const SizedBox(height: 6),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _waiting ? null : () => _test(locked: true),
          child: Text(
            _waiting ? 'Lock your phone now' : 'See it on the lock screen',
          ),
        ),
      ],
    );
  }
}

class _ToneRow extends StatelessWidget {
  const _ToneRow({
    required this.tone,
    required this.chosen,
    required this.onTap,
  });
  final Tone tone;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SettingRow(
    title: tone.label,
    subtitle: tone.about,
    onTap: onTap,
    trailing: Radio<Tone>(value: tone),
  );
}

/// The reminder as Android shows it, over a plain lock screen.
class ReminderPreview extends StatelessWidget {
  const ReminderPreview({
    super.key,
    required this.store,
    required this.style,
    required this.today,
  });
  final AppStore store;
  final ReminderStyle style;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // The person's own next renewal, or an example.
    final sub = renewalsIn(store.items, YearMonth.of(today))
        .followedBy(renewalsIn(store.items, YearMonth.of(today).plus(1)))
        .where((r) => !r.date.isBefore(today))
        .firstOrNull
        ?.sub;
    final minor = sub?.amountMinor ?? 64900;
    final date = today.add(const Duration(days: 2));
    final (title, body) = reminderText(
      name: sub?.name ?? 'Netflix',
      kind: sub?.ask == Ask.pay ? Reminding.pay : Reminding.keep,
      date: date,
      shownOn: today,
      price: minor > 0 && !style.hidePrices ? store.currency.format(minor) : '',
    );
    final clock = TimeOfDay(
      hour: style.usualMinute ~/ 60,
      minute: style.usualMinute % 60,
    );
    String two(int n) => n.toString().padLeft(2, '0');
    return Semantics(
      label: style.lockScreen
          ? 'On the lock screen: $title. $body'
          : 'Nothing shows on the lock screen',
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
          decoration: BoxDecoration(
            color: c.chip,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${two(clock.hour)}:${two(clock.minute)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 52,
                  height: 1,
                  letterSpacing: -2,
                  fontWeight: FontWeight.w500,
                  color: c.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${weekdayNames[today.weekday - 1]} ${today.day} '
                '${monthName(today.month)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 22),
              // Keeps its height, so the page doesn't jump when it is hidden.
              AnimatedOpacity(
                opacity: style.lockScreen ? 1 : 0,
                duration: const Duration(milliseconds: 200),
                child: _card(context, sub, title, body),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(
    BuildContext context,
    Subscription? sub,
    String title,
    String body,
  ) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        letterSpacing: -0.2,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      body,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              LogoTile(
                name: sub?.name ?? 'Netflix',
                logo: sub?.logo ?? '',
                color: sub?.color ?? neutralTile,
                size: 44,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            sub?.ask == Ask.pay
                ? 'Remind me tomorrow      Paid'
                : 'Cancel      Keep',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: c.red,
            ),
          ),
        ],
      ),
    );
  }
}
