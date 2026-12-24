import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../data/store.dart';
import '../services/reminders.dart';
import '../services/updater.dart';
import 'home_page.dart';
import 'items_page.dart';
import 'line_icon.dart';
import 'settings_page.dart';
import 'theme.dart';
import 'update_sheet.dart';

/// The tabs. Each keeps its place while another is showing.
class AppShell extends StatefulWidget {
  const AppShell({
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

  /// Null when something else, like the Play Store, handles updates.
  final Updater? updater;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  void _show(int tab) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Back goes to the calendar first, then leaves the app.
    canPop: _tab == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _show(0);
    },
    child: Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          HomePage(
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
          ),
          ItemsPage(
            store: widget.store,
            reminders: widget.reminders,
            today: widget.today,
          ),
          SettingsPage(
            store: widget.store,
            session: widget.session,
            reminders: widget.reminders,
            today: widget.today,
            updater: widget.updater,
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.updater case final u?) UpdateBanner(updater: u),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.colors.line)),
            ),
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _show,
              destinations: const [
                NavigationDestination(
                  icon: LineIcon(Line.calendar),
                  label: 'Calendar',
                ),
                NavigationDestination(
                  icon: LineIcon(Line.list),
                  label: 'Everything',
                ),
                NavigationDestination(
                  icon: LineIcon(Line.sliders),
                  label: 'Settings',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
