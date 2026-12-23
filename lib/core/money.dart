enum Currency {
  inr('₹', 'Indian rupee'),
  usd(r'$', 'US dollar'),
  eur('€', 'Euro'),
  gbp('£', 'British pound'),
  nzd(r'NZ$', 'New Zealand dollar');

  const Currency(this.symbol, this.label);
  final String symbol;
  final String label;

  static Currency parse(String? name) =>
      values.firstWhere((c) => c.name == name, orElse: () => Currency.inr);

  String format(int minor) {
    final whole = (minor ~/ 100).toString();
    final cents = minor % 100;
    // Whole amounts read better without ".00".
    final rest = cents == 0 ? '' : '.${cents.toString().padLeft(2, '0')}';
    return '$symbol${_group(whole)}$rest';
  }

  /// 1,23,456 for rupees; 123,456 for everything else.
  String _group(String digits) {
    if (digits.length <= 3) return digits;
    var head = digits.substring(0, digits.length - 3);
    final tail = digits.substring(digits.length - 3);
    final size = this == Currency.inr ? 2 : 3;
    final parts = <String>[];
    while (head.length > size) {
      parts.insert(0, head.substring(head.length - size));
      head = head.substring(0, head.length - size);
    }
    parts.insert(0, head);
    return '${parts.join(',')},$tail';
  }
}

/// Parses "1,499.50" to 149950. Returns null when it is not a valid price.
int? parseMinor(String text) {
  final t = text.replaceAll(',', '').trim();
  if (t.isEmpty) return 0;
  final m = RegExp(r'^(\d{1,9})(?:\.(\d{0,2}))?$').firstMatch(t);
  if (m == null) return null;
  final cents = (m[2] ?? '').padRight(2, '0');
  return int.parse(m[1]!) * 100 + int.parse(cents);
}
