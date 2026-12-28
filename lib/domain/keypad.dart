import 'money.dart';

final _operator = RegExp(r'[+\-]');

/// The text after pressing [key] (a digit, `.`, `+`, `-` or `<` to delete).
String pressKey(String text, String key) {
  if (key == '<') {
    return text.isEmpty ? '' : text.substring(0, text.length - 1);
  }
  final last = text.split(_operator).last;
  if (key == '+' || key == '-') {
    if (text.isEmpty) return text;
    if (last.isEmpty || last.endsWith('.')) {
      return '${text.substring(0, text.length - 1)}$key';
    }
    return '$text$key';
  }
  if (key == '.') {
    if (last.contains('.')) return text;
    return last.isEmpty ? '${text}0.' : '$text.';
  }
  if (last.contains('.') && last.length - last.indexOf('.') > 2) return text;
  if (last == '0') return '${text.substring(0, text.length - 1)}$key';
  if (last.length >= 9 && !last.contains('.')) return text;
  return '$text$key';
}

/// The sum, or null if there is nothing to add or it falls below zero.
Money? evaluate(String text) {
  var total = 0;
  var any = false;
  for (final m in RegExp(r'([+\-]?)([0-9.]+)').allMatches(text)) {
    final value = Money.tryParse(m[2]!);
    if (value == null) return null;
    total += m[1] == '-' ? -value.minor : value.minor;
    any = true;
  }
  return !any || total < 0 ? null : Money(total);
}
