/// Finds a logo for whatever the user typed. Pure Dart; the data comes from
/// assets/logos/brands.tsv, built by tool/build_logos.py.
library;

enum BrandKind { glyph, colour, web }

class Brand {
  const Brand({
    required this.kind,
    required this.slug,
    required this.title,
    required this.hex,
    required this.data,
    required this.popular,
  });

  final BrandKind kind;
  final String slug;
  final String title;
  final String hex;

  /// An SVG path for [BrandKind.glyph], a domain for [BrandKind.web].
  final String data;
  final bool popular;

  int get color => 0xFF000000 | (int.tryParse(hex, radix: 16) ?? 0x111113);
}

class BrandIndex {
  BrandIndex._(this._bySlug, this._byName, this._names);

  final Map<String, Brand> _bySlug;
  final Map<String, Brand> _byName;
  final List<(String, Brand)> _names;

  static final empty = BrandIndex._({}, {}, []);

  int get length => _bySlug.length;

  factory BrandIndex.parse(String tsv) {
    final bySlug = <String, Brand>{};
    final byName = <String, Brand>{};
    final names = <(String, Brand)>[];
    final aliases = <(String, Brand)>[];
    for (final line in tsv.split('\n')) {
      final c = line.split('\t');
      if (c.length < 7) continue;
      final b = Brand(
        kind: switch (c[0]) {
          'p' => BrandKind.glyph,
          'c' => BrandKind.colour,
          _ => BrandKind.web,
        },
        slug: c[1],
        title: c[2],
        hex: c[3],
        data: c[5],
        popular: c[6] == '1',
      );
      bySlug[b.slug] = b;
      names.add((normalise(b.title), b));
      if (c[4].isNotEmpty) {
        for (final a in c[4].split('|')) {
          aliases.add((normalise(a), b));
        }
      }
    }
    for (final (n, b) in names.followedBy(aliases)) {
      if (n.isNotEmpty) byName.putIfAbsent(n, () => b);
    }
    return BrandIndex._(bySlug, byName, [...names, ...aliases]);
  }

  static String normalise(String s) => s
      .toLowerCase()
      .replaceAll('+', 'plus')
      .replaceAll('&', 'and')
      .replaceAll(RegExp('[^a-z0-9]'), '');

  Brand? bySlug(String slug) => _bySlug[slug];

  /// Words that name a plan, not a service: "Spotify Family", "Jio recharge".
  static const _planWords = {
    'premium', 'plus', 'pro', 'family', 'duo', 'student', 'individual', //
    'basic', 'standard', 'mobile', 'plan', 'subscription', 'membership',
    'monthly', 'yearly', 'annual', 'bill', 'recharge', 'broadband', 'fiber',
    'fibre', 'postpaid', 'prepaid', 'wifi', 'internet', 'emi', 'renewal',
    'account', 'app',
  };

  /// Brands whose names are also everyday things people track. They still show
  /// up in search, but are never picked automatically.
  static const _everyday = {
    'wifi', 'passport', 'visa', 'express', 'go', 'box', 'line', 'dash', //
    'ai', 'internet', 'mobile', 'bill',
  };

  /// The logo to use without asking, or null when unsure. A wrong logo is worse
  /// than none, so only whole names count.
  Brand? match(String typed) {
    Brand? exact(List<String> words) {
      final n = normalise(words.join());
      return _everyday.contains(n) ? null : _byName[n];
    }

    final words = typed.trim().split(RegExp(r'[\s\-–:,()/]+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return null;
    final whole = exact(words);
    if (whole != null) return whole;

    final core = [
      for (final w in words)
        if (!_planWords.contains(w.toLowerCase())) w,
    ];
    if (core.isNotEmpty && core.length < words.length) {
      final b = exact(core);
      if (b != null) return b;
    }
    // "Netflix for mum": only well-known services, and only at the start.
    for (var n = words.length - 1; n > 0; n--) {
      final head = words.sublist(0, n);
      final b = exact(head);
      if (b != null && b.popular && normalise(head.join()).length >= 3) {
        return b;
      }
    }
    return null;
  }

  /// Best matches first: exact, then popular, then shorter names.
  List<Brand> search(String query, {int limit = 40}) {
    final q = normalise(query);
    if (q.isEmpty) {
      return [
        for (final b in _bySlug.values)
          if (b.popular && b.kind != BrandKind.web) b,
      ].take(limit).toList();
    }
    final scored = <Brand, int>{};
    for (final (n, b) in _names) {
      final at = n.indexOf(q);
      if (at < 0) continue;
      final score =
          (n == q ? 0 : 1000) +
          (at == 0 ? 0 : 2000) +
          (b.popular ? 0 : 500) +
          n.length;
      final old = scored[b];
      if (old == null || score < old) scored[b] = score;
    }
    final out = scored.keys.toList()
      ..sort((a, b) => scored[a]!.compareTo(scored[b]!));
    return out.length > limit ? out.sublist(0, limit) : out;
  }
}

/// Turns "https://www.Example.com/x" or "example.com" into "example.com".
/// Null when it isn't a public website name.
String? parseDomain(String text) {
  var t = text.trim().toLowerCase();
  t = t.replaceFirst(RegExp(r'^https?://'), '').split(RegExp('[/?#]')).first;
  t = t.replaceFirst(RegExp(r'^www\.'), '');
  final ok = RegExp(
    r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,24}$',
  ).hasMatch(t);
  return ok && t.length <= 253 && !t.endsWith('.local') ? t : null;
}
