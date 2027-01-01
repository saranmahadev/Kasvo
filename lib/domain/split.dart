import 'money.dart';

/// Splits [total] into [people] shares that add up to it exactly.
List<Money> splitEqually(Money total, int people) {
  if (people < 1) throw ArgumentError.value(people, 'people');
  if (total.isNegative) throw ArgumentError.value(total, 'total');
  final base = total.minor ~/ people;
  final extra = total.minor % people;
  return [for (var i = 0; i < people; i++) Money(base + (i < extra ? 1 : 0))];
}

/// Splits [total] in proportion to [weights], adding up to it exactly.
List<Money> splitByWeights(Money total, List<int> weights) {
  final sum = weights.fold(0, (a, b) => a + b);
  if (sum <= 0 || weights.any((w) => w < 0) || total.isNegative) {
    throw ArgumentError('cannot split');
  }
  final parts = [for (final w in weights) total.minor * w ~/ sum];
  var left = total.minor - parts.fold(0, (a, b) => a + b);
  for (var i = 0; left > 0; i = (i + 1) % parts.length) {
    if (weights[i] == 0) continue;
    parts[i]++;
    left--;
  }
  return [for (final p in parts) Money(p)];
}
