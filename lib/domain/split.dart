import 'money.dart';

/// Splits [total] into [people] shares that add up to it exactly.
List<Money> splitEqually(Money total, int people) {
  if (people < 1) throw ArgumentError.value(people, 'people');
  if (total.isNegative) throw ArgumentError.value(total, 'total');
  final base = total.minor ~/ people;
  final extra = total.minor % people;
  return [for (var i = 0; i < people; i++) Money(base + (i < extra ? 1 : 0))];
}
