/// Everyday things people pay for, each with an icon: rent, EMI, school fees.
/// Pure Dart; the data comes from assets/icons/things.json, built from
/// tool/things.txt by tool/build_things.py.
library;

import 'dart:convert';

import 'billing.dart';

class Thing {
  const Thing(this.group, this.name, this.icon, this.words);
  final String group;
  final String name;
  final String icon;

  /// Other names for it, in lower case.
  final List<String> words;
}

class Things {
  Things(this.all, this.paths);

  factory Things.parse(String json) {
    final j = jsonDecode(json) as Map<String, dynamic>;
    return Things([
      for (final row in (j['rows'] as List).cast<List<dynamic>>())
        Thing(
          row[0] as String,
          row[1] as String,
          row[2] as String,
          (row[3] as List).cast<String>(),
        ),
    ], (j['paths'] as Map<String, dynamic>).cast<String, String>());
  }

  static Things instance = Things(const [], const {});

  final List<Thing> all;

  /// Icon name to SVG path, drawn in a 256 x 256 box.
  final Map<String, String> paths;

  /// Used when nothing fits a name.
  static const plain = 'tag';

  /// Groups where the question is whether it is still worth it. The rest are
  /// bills, where the question is whether they are paid.
  static const _optional = {'Fun', 'Apps and work', 'Shopping and memberships'};
  static const _alsoOptional = {
    'Gym', 'Yoga', 'Running club', 'Sports club', 'Tiffin', 'Wine club', //
    'Broadband', 'DTH', 'Newspaper', 'Data pack', 'Landline', 'Online course',
    'Furniture rental', 'Storage unit',
  };

  final _found = <String, Thing?>{};

  /// The best thing for whatever someone typed: the longest name in it.
  Thing? find(String typed) => _found.putIfAbsent(typed, () {
    if (_found.length > 500) _found.clear();
    final s = ' ${typed.toLowerCase().trim()} ';
    Thing? best;
    var size = 0;
    for (final t in all) {
      for (final w in [t.name.toLowerCase(), ...t.words]) {
        if (w.length > size && s.contains(' $w ')) (best, size) = (t, w.length);
      }
    }
    return best;
  });

  Thing? named(String name) {
    final n = name.trim().toLowerCase();
    return all.where((t) => t.name.toLowerCase() == n).firstOrNull;
  }

  Ask askFor(String name) {
    final t = find(name);
    return t == null ||
            _optional.contains(t.group) ||
            _alsoOptional.contains(t.name)
        ? Ask.keep
        : Ask.pay;
  }

  /// Best matches first. Everything, in its groups, for an empty search.
  List<Thing> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    int score(Thing t) {
      final n = t.name.toLowerCase();
      if (n.startsWith(q)) return 0;
      if (n.contains(q)) return 1;
      if (t.words.any((w) => w.startsWith(q))) return 2;
      // Inside a word only for longer searches: "emi" is not "chemist".
      return q.length > 3 && t.words.any((w) => w.contains(q)) ? 3 : 9;
    }

    return [
      for (var want = 0; want < 4; want++)
        for (final t in all)
          if (score(t) == want) t,
    ];
  }
}

extension AskOf on Subscription {
  /// What to ask before a payment, chosen or worked out from the name.
  Ask get ask => askChoice ?? Things.instance.askFor(name);
}
