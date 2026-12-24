import 'package:flutter/material.dart';

import '../core/config.dart';
import '../services/updater.dart';
import 'brand_mark.dart';
import 'line_icon.dart';
import 'theme.dart';

/// Sits above the tabs when there is a new version, or just was one.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key, required this.updater});
  final Updater updater;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: updater,
    builder: (context, _) => AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: updater.wantsBanner ? _bar(context) : const SizedBox.shrink(),
    ),
  );

  Widget _bar(BuildContext context) {
    final c = context.colors;
    final update = updater.available;
    final done = updater.justUpdated;
    final (title, line, action) = done
        ? ('TickPocket is updated', 'Version ${Config.version}', "What's new")
        : switch (updater.step) {
            UpdateStep.downloading => (
              'Downloading the update',
              '${(updater.progress * 100).round()}%',
              'Show',
            ),
            UpdateStep.ready => (
              'Update downloaded',
              'Version ${update!.version}',
              'Install',
            ),
            _ => (
              'Update available',
              'Version ${update!.version}, ${update.megabytes}',
              'Update',
            ),
          };
    void open() {
      if (done) {
        updater.dismiss();
        showWhatsNew(context);
      } else {
        showUpdate(context, updater);
      }
    }

    return Semantics(
      container: true,
      liveRegion: updater.step != UpdateStep.downloading,
      child: Material(
        color: c.paper,
        child: InkWell(
          onTap: open,
          child: Container(
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.line)),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
                child: Row(
                  children: [
                    const BrandMark(size: 32),
                    const SizedBox(width: 12),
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
                          Text(
                            line,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        textStyle: const TextStyle(
                          fontFamily: 'Instrument Sans',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: open,
                      child: Text(action),
                    ),
                    IconButton(
                      tooltip: done ? 'Close' : 'Not now',
                      icon: LineIcon(Line.close, size: 20, color: c.muted),
                      onPressed: updater.dismiss,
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
}

Future<void> _sheet(BuildContext context, WidgetBuilder body) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: body(sheet),
        ),
      ),
    );

/// What the new version brings, and the button that installs it.
Future<void> showUpdate(BuildContext context, Updater updater) => _sheet(
  context,
  (sheet) => ListenableBuilder(
    listenable: updater,
    builder: (context, _) {
      final c = context.colors;
      final update = updater.available;
      if (update == null) return const SizedBox.shrink();
      final step = updater.step;
      final notes = update.since(Config.version);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: _Notes(notes: notes, title: "What's new"),
          ),
          const SizedBox(height: 16),
          if (step == UpdateStep.downloading) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: updater.progress,
                minHeight: 8,
                color: c.accent,
                backgroundColor: c.chip,
                semanticsLabel: 'Downloading',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Downloading, ${(updater.progress * 100).round()}% of '
              '${update.megabytes}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: c.ink),
            ),
            const SizedBox(height: 18),
          ] else ...[
            FilledButton(
              onPressed: updater.install,
              child: Text(switch (step) {
                UpdateStep.ready => 'Install',
                UpdateStep.failed => 'Try again',
                _ => 'Update now, ${update.megabytes}',
              }),
            ),
            const SizedBox(height: 12),
            Text(
              step == UpdateStep.failed
                  ? "That didn't work. Check your connection and free space."
                  : 'Android will ask you to confirm. Your items stay as they '
                        'are.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: step == UpdateStep.failed ? c.red : c.muted,
              ),
            ),
          ],
        ],
      );
    },
  ),
);

/// The list for the version that is installed.
Future<void> showWhatsNew(BuildContext context) async {
  final all = await WhatsNew.installed();
  if (!context.mounted) return;
  await _sheet(
    context,
    (_) => _Notes(notes: all.take(4).toList(), title: "What's new"),
  );
}

class _Notes extends StatelessWidget {
  const _Notes({required this.notes, required this.title});
  final List<WhatsNew> notes;
  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      shrinkWrap: true,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 24,
              letterSpacing: -0.6,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
        ),
        for (final n in notes) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Text(
              'Version ${n.version}',
              style: TextStyle(fontSize: 16, color: c.muted),
            ),
          ),
          for (final (name, lines) in n.sections) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: name == 'New' ? c.red : c.ink,
                ),
              ),
            ),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: LineIcon(
                        name == 'Removed' ? Line.minus : Line.check,
                        size: 18,
                        color: c.muted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        line,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.4,
                          color: c.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}
