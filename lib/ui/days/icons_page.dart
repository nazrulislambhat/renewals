import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/brands.dart';
import '../../core/things.dart';
import '../../services/logos.dart';
import '../icon_art.dart';
import '../logo_picker.dart';
import '../theme.dart';
import 'parts.dart';

/// Every icon, and every company logo once you search. Closes with a [LogoRef].
class IconsPage extends StatefulWidget {
  const IconsPage({super.key, required this.name, required this.logo});
  final String name;
  final String logo;

  @override
  State<IconsPage> createState() => _IconsPageState();
}

class _IconsPageState extends State<IconsPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _picture() async {
    final navigator = Navigator.of(context);
    final ref = await showLogoPicker(context, name: widget.name);
    if (ref != null) navigator.pop(ref);
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.text.trim();
    final now = IconArt.of(widget.logo, widget.name);
    final seen = <String>{};
    final tiles = [
      for (final t in Things.instance.search(q))
        if (seen.add(t.icon)) (t.name, LogoRef.icon(t.icon)),
      if (q.length > 1)
        for (final b in Logos.instance.index.search(q, limit: 30))
          if (b.kind != BrandKind.web) (b.title, LogoRef.brand(b)),
    ];
    return DaysFrame(
      trailing: LineButton(
        'Use a picture',
        onPressed: () => unawaited(_picture()),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 14),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BigTitle('Pick an icon'),
                  const FieldLabel('Search for a thing or a company', top: 18),
                  TextField(
                    controller: _query,
                    style: const TextStyle(fontSize: 20),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (tiles.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 20),
                      child: Text(
                        'Nothing by that name. Try another word, or use a '
                        'picture of your own.',
                        style: TextStyle(fontSize: 17, height: 1.4),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 76,
                mainAxisExtent: 70,
                crossAxisSpacing: 4,
                mainAxisSpacing: 4,
              ),
              itemCount: tiles.length,
              itemBuilder: (context, i) {
                final (name, ref) = tiles[i];
                final art = IconArt.of(ref, name);
                final on =
                    art is ShapeArt && now is ShapeArt && art.id == now.id;
                return _Tile(
                  name: name,
                  art: art,
                  on: on,
                  onTap: () => Navigator.pop(context, ref),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.name,
    required this.art,
    required this.on,
    required this.onTap,
  });
  final String name;
  final IconArt art;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: on,
      label: name,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: on ? c.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Center(
            child: ArtIcon(art, size: 46, color: on ? Colors.white : c.ink),
          ),
        ),
      ),
    );
  }
}
