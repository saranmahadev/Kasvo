/// An exact amount in minor units (paise, cents). Never a double.
class Money implements Comparable<Money> {
  const Money(this.minor);

  final int minor;

  static const zero = Money(0);
  static const _symbols = {'INR': '₹', 'USD': r'$', 'EUR': '€', 'GBP': '£'};

  Money operator +(Money other) => Money(minor + other.minor);
  Money operator -(Money other) => Money(minor - other.minor);
  bool get isNegative => minor < 0;

  /// `₹1,23,456.50`. INR groups as lakhs and crores; paise show only if set.
  String format({String currency = 'INR'}) {
    final abs = minor.abs();
    final whole = _group('${abs ~/ 100}', indian: currency == 'INR');
    final cents = abs % 100;
    final fraction = cents == 0 ? '' : '.${'$cents'.padLeft(2, '0')}';
    final sign = isNegative ? '−' : '';
    return '$sign${_symbols[currency] ?? '$currency '}$whole$fraction';
  }

  static String _group(String digits, {required bool indian}) {
    if (digits.length <= 3) return digits;
    var head = digits.substring(0, digits.length - 3);
    var out = digits.substring(digits.length - 3);
    final size = indian ? 2 : 3;
    while (head.length > size) {
      out = '${head.substring(head.length - size)},$out';
      head = head.substring(0, head.length - size);
    }
    return '$head,$out';
  }

  @override
  int compareTo(Money other) => minor.compareTo(other.minor);

  @override
  bool operator ==(Object other) => other is Money && other.minor == minor;

  @override
  int get hashCode => minor.hashCode;

  @override
  String toString() => 'Money($minor)';
}
