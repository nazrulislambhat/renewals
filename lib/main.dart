import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_pages.dart';
import 'auth/session.dart';
import 'core/billing.dart';
import 'core/config.dart';
import 'data/store.dart';
import 'services/answers.dart';
import 'services/logos.dart';
import 'services/reminders.dart';
import 'services/updater.dart';
import 'ui/shell.dart';
import 'ui/top_nav.dart' show isWide;
import 'ui/theme.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Flutter draws its own pixels, so screen readers need this from the start.
  if (kIsWeb) binding.ensureSemantics();
  final prefs = await SharedPreferences.getInstance();
  final logos = Logos.instance;
  try {
    await logos.load();
  } catch (e) {
    debugPrint('Logos unavailable: $e');
  }
  final reminders = Reminders(prefs);
  try {
    await reminders.init();
  } catch (e) {
    // The app is still useful without notifications.
    debugPrint('Notifications unavailable: $e');
  }
  if (Config.hasBackend) {
    await Supabase.initialize(
      url: Config.supabaseUrl,
      publishableKey: Config.supabaseKey,
    );
  }
  late final AppStore store;
  store = AppStore(
    prefs,
    answers: Answers.waiting,
    onChanged: (items) {
      unawaited(reminders.reschedule(items, store.currency));
      unawaited(logos.backfill(items, store.fillLogo));
    },
  );
  final session = AppSession(store);
  final updater = Config.selfUpdate ? Updater(prefs) : null;
  runApp(
    TickPocketApp(
      store: store,
      session: session,
      reminders: reminders,
      updater: updater,
    ),
  );
  if (updater != null) unawaited(updater.start());
  await session.start();
}

class TickPocketApp extends StatefulWidget {
  const TickPocketApp({
    super.key,
    required this.store,
    required this.session,
    required this.reminders,
    this.updater,
  });

  final AppStore store;
  final AppSession session;
  final Reminders reminders;
  final Updater? updater;

  @override
  State<TickPocketApp> createState() => _TickPocketAppState();
}

class _TickPocketAppState extends State<TickPocketApp> {
  late DateTime _today = dateOnly(DateTime.now());
  late final AppLifecycleListener _lifecycle;
  Timer? _often;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
    // A tab can stay open all day while the phone makes changes.
    if (kIsWeb) {
      _often = Timer.periodic(const Duration(minutes: 2), (_) {
        final state = WidgetsBinding.instance.lifecycleState;
        if (state == AppLifecycleState.resumed) unawaited(_onResume());
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _often?.cancel();
    super.dispose();
  }

  /// Picks up a new day, a new time zone, changed permissions and other
  /// devices' edits.
  Future<void> _onResume() async {
    setState(() => _today = dateOnly(DateTime.now()));
    unawaited(widget.updater?.check());
    if (widget.session.stage != Stage.ready) return;
    await widget.store.catchUp();
    await widget.reminders.refreshStatus();
    await widget.reminders.reschedule(
      widget.store.items,
      widget.store.currency,
    );
    await widget.store.sync();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.store.appearance,
    builder: (context, mode, _) => _app(mode),
  );

  Widget _app(ThemeMode mode) => MaterialApp(
    title: 'TickPocket',
    themeMode: mode,
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    builder: (context, child) {
      if (!isWide(context)) {
        return Theme(
          data: buildTheme(Theme.of(context).brightness, phone: true),
          child: child!,
        );
      }
      final theme = Theme.of(context);
      return Theme(
        data: theme.copyWith(
          snackBarTheme: theme.snackBarTheme.copyWith(width: 440),
        ),
        child: child!,
      );
    },
    home: ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) => switch (widget.session.stage) {
        Stage.loading => const Scaffold(),
        Stage.signedOut => SignInPage(session: widget.session),
        Stage.newPassword => NewPasswordPage(session: widget.session),
        Stage.ready => AppShell(
          store: widget.store,
          session: widget.session,
          reminders: widget.reminders,
          today: _today,
          updater: widget.updater,
          offerSeveral: true,
        ),
      },
    ),
  );
}
