import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/brands.dart';
import '../services/logos.dart';
import 'badge.dart';
import 'theme.dart';

/// Returns a [LogoRef] value, or null when closed without choosing.
Future<String?> showLogoPicker(BuildContext context, {required String name}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _LogoPicker(name: name),
    );

class _LogoPicker extends StatefulWidget {
  const _LogoPicker({required this.name});
  final String name;

  @override
  State<_LogoPicker> createState() => _LogoPickerState();
}

class _LogoPickerState extends State<_LogoPicker> {
  final _query = TextEditingController();
  late List<Brand> _results = Logos.instance.index.search('');
  String? _busy;
  String? _error;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _run(String label, Future<String?> Function() action) async {
    if (_busy != null) return;
    setState(() {
      _busy = label;
      _error = null;
    });
    try {
      final ref = await action();
      if (!mounted) return;
      if (ref != null) {
        Navigator.pop(context, ref);
        return;
      }
    } on LogoException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('Logo picker: $e');
      if (mounted) {
        setState(() => _error = "That didn't work. Please try again.");
      }
    }
    if (mounted) setState(() => _busy = null);
  }

  void _upload() => _run('Fitting your picture…', () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    return Logos.instance.fit(await file.readAsBytes());
  });

  void _website(String domain) => _run('Looking on $domain…', () async {
    final logo = await Logos.instance.fromWebsite(domain);
    if (logo == null) {
      throw LogoException('No logo found on $domain. Try uploading one.');
    }
    return logo;
  });

  Future<void> _askWebsite() async {
    final domain = await showDialog<String>(
      context: context,
      builder: (_) => const _WebsiteDialog(),
    );
    if (domain != null) _website(domain);
  }

  void _choose(Brand b) {
    if (b.kind == BrandKind.web) {
      _website(b.data);
    } else if (_busy == null) {
      Navigator.pop(context, LogoRef.brand(b));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final status = _busy ?? _error;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverList.list(
              children: [
                ListTile(
                  leading: const Icon(Icons.add_photo_alternate_outlined),
                  title: const Text('Upload a picture'),
                  subtitle: const Text('Trimmed and centred for you'),
                  enabled: _busy == null,
                  onTap: _upload,
                ),
                ListTile(
                  leading: const Icon(Icons.language),
                  title: const Text('Get it from a website'),
                  subtitle: const Text('Type an address like example.com'),
                  enabled: _busy == null,
                  onTap: _askWebsite,
                ),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Choose automatically'),
                  subtitle: const Text('Matches the name'),
                  enabled: _busy == null,
                  onTap: () => Navigator.pop(context, LogoRef.auto),
                ),
                ListTile(
                  leading: const Icon(Icons.text_fields),
                  title: const Text('Use a letter'),
                  enabled: _busy == null,
                  onTap: () => Navigator.pop(context, LogoRef.none),
                ),
                if (status != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        status,
                        style: TextStyle(
                          color: _busy == null
                              ? const Color(0xFFDC2626)
                              : c.muted,
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    controller: _query,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      labelText: 'Search ${Logos.instance.index.length} logos',
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (q) => setState(
                      () => _results = Logos.instance.index.search(q),
                    ),
                  ),
                ),
                if (_results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No match. Upload a picture or use its website instead.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.muted),
                    ),
                  ),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 92,
                  mainAxisExtent:
                      66 + MediaQuery.textScalerOf(context).scale(34),
                ),
                itemCount: _results.length,
                itemBuilder: (_, i) => _result(_results[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _result(Brand b) => Semantics(
    button: true,
    label: b.title,
    excludeSemantics: true,
    onTap: () => _choose(b),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _choose(b),
      child: Column(
        children: [
          const SizedBox(height: 8),
          LogoTile(
            name: b.title,
            logo: b.kind == BrandKind.web ? LogoRef.none : LogoRef.brand(b),
            color: 0xFF66666E,
            size: 46,
          ),
          const SizedBox(height: 5),
          Expanded(
            child: Text(
              b.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, height: 1.2),
            ),
          ),
        ],
      ),
    ),
  );
}

class _WebsiteDialog extends StatefulWidget {
  const _WebsiteDialog();

  @override
  State<_WebsiteDialog> createState() => _WebsiteDialogState();
}

class _WebsiteDialogState extends State<_WebsiteDialog> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final domain = parseDomain(_text.text);
    if (domain == null) {
      setState(() => _error = 'Enter an address like example.com');
      return;
    }
    Navigator.pop(context, domain);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Service website'),
    content: TextField(
      controller: _text,
      autofocus: true,
      autocorrect: false,
      keyboardType: TextInputType.url,
      decoration: InputDecoration(labelText: 'Website', errorText: _error),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _submit, child: const Text('Find logo')),
    ],
  );
}
