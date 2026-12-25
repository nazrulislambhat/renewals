import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/billing.dart';
import '../../core/dates.dart';
import '../../core/money.dart';
import '../../core/standing.dart';
import '../../data/store.dart';
import '../../services/phone.dart';
import '../icon_art.dart';
import '../theme.dart';
import 'parts.dart';
import 'words.dart';

/// Marks something as being cancelled, to ask about again tomorrow.
Future<void> startCancelling(AppStore store, Standing x) => store.decide(
  x.sub.id,
  Decision.cancelling,
  x.next,
  x.today.add(const Duration(days: 1)),
);

/// How to cancel something. Closes with true once it is cancelled.
class CancelPage extends StatelessWidget {
  const CancelPage({super.key, required this.store, required this.item});
  final AppStore store;
  final Standing item;

  Future<void> _send(BuildContext context, String message) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!kIsWeb && await Phone.share(message)) return;
    await Clipboard.setData(ClipboardData(text: message));
    messenger.showSnackBar(
      const SnackBar(content: Text('Copied. Paste it into a message.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final message = cancelMessage(item);
    return DaysPage(
      bottom: [
        MainButton(
          'I’ve cancelled it',
          onPressed: () => Navigator.pop(context, true),
        ),
        LineButton(
          'Remind me tomorrow',
          onPressed: () => Navigator.pop(context),
        ),
      ],
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: BigTitle(
                'Cancel ${item.sub.name} ${cancelBy(item)}',
                size: 46,
              ),
            ),
            const SizedBox(width: 8),
            ArtIcon(IconArt.item(item.sub), size: 84, color: c.red),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'We can’t cancel it for you, but here’s the message to send them.',
          style: TextStyle(fontSize: 18, height: 1.45),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          decoration: BoxDecoration(
            color: c.chip,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
              bottomLeft: Radius.circular(24),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: SelectableText(
            message,
            style: const TextStyle(fontSize: 19, height: 1.45),
          ),
        ),
        const SizedBox(height: 14),
        MainButton(
          kIsWeb ? 'Copy this message' : 'Send this message',
          height: 60,
          size: 19,
          radius: 22,
          outline: c.ink,
          onPressed: () => unawaited(_send(context, message)),
        ),
        const SizedBox(height: 22),
        Text(
          store.currency == Currency.inr
              ? 'Paying by UPI AutoPay or card? Stop the payment there too.'
              : 'Paying by card or from your bank? Stop the payment there too.',
          style: const TextStyle(fontSize: 17, height: 1.45),
        ),
      ],
    );
  }
}

/// The good news: what stays with them now that it is cancelled.
class GonePage extends StatefulWidget {
  const GonePage({super.key, required this.store, required this.item});
  final AppStore store;
  final Standing item;

  @override
  State<GonePage> createState() => _GonePageState();
}

class _GonePageState extends State<GonePage>
    with SingleTickerProviderStateMixin {
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1060),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _play.value = 1;
    } else {
      unawaited(_play.forward());
      unawaited(HapticFeedback.mediumImpact());
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.item, s = x.sub, store = widget.store;
    const ink = Color(0xFF17181C);
    final next = Board(store.items, x.today).asking.firstOrNull;
    final when = x.next;
    // One-time payments save their price once, not every year.
    final once = s.cycle == BillingCycle.once;
    final total = s.yearMinor;
    return AnnotatedRegion(
      value: barsOn(ink),
      child: Scaffold(
        backgroundColor: ink,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: daysWidth),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          reverse: true,
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: box.maxHeight,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AnimatedBuilder(
                                  animation: _play,
                                  builder: (context, _) => Tick(
                                    size: (box.maxHeight * 0.38).clamp(80, 250),
                                    color: Colors.white,
                                    drawn: const Interval(
                                      0.11,
                                      0.55,
                                      curve: Cubic(.6, 0, .2, 1),
                                    ).transform(_play.value),
                                  ),
                                ),
                                const SizedBox(height: 28),
                                if (total > 0) ...[
                                  Semantics(
                                    label: store.currency.format(total),
                                    excludeSemantics: true,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: AnimatedBuilder(
                                        animation: _play,
                                        builder: (context, _) => Text(
                                          store.currency.format(_part(total)),
                                          textScaler: TextScaler.noScaling,
                                          style: const TextStyle(
                                            fontSize: 76,
                                            height: 1,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: -4.9,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                BigTitle(
                                  total == 0
                                      ? '${s.name} is cancelled'
                                      : once
                                      ? 'stays in your pocket'
                                      : 'a year stays in your pocket',
                                  size: 34,
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  '${total == 0 ? '' : '${s.name} is cancelled. '}'
                                  '${when == null ? '' : 'We’ll check on '
                                            '${when.day} '
                                            '${monthName(when.month)} that they '
                                            'didn’t charge you.'}',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 36),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          MainButton(
                            next == null ? 'Done' : 'Next: ${next.sub.name}',
                            fill: Colors.white,
                            color: ink,
                            onPressed: () => Navigator.pop(context),
                          ),
                          LineButton(
                            'Undo',
                            color: Colors.white,
                            onPressed: () {
                              unawaited(store.decide(s.id, Decision.none));
                              Navigator.pop(context);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Whole rupees on the way up, the exact amount at the end.
  int _part(int total) {
    final t = const Interval(
      0.25,
      1,
      curve: Curves.easeOutCubic,
    ).transform(_play.value);
    return t == 1 ? total : (total * t) ~/ 100 * 100;
  }
}
