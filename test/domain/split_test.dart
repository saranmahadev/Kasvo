import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/split.dart';

void main() {
  test('FND-4 splits a dinner into equal shares', () {
    expect(
      splitEqually(const Money(200000), 4),
      List.filled(4, const Money(50000)),
    );
  });

  test('FND-4 gives leftover paise to the first people', () {
    final shares = splitEqually(const Money(10000), 3);
    expect(shares.map((m) => m.minor), [3334, 3333, 3333]);
    expect(shares.fold(const Money(0), (a, b) => a + b), const Money(10000));
  });

  test('FND-4 needs at least one person and a total that is not negative', () {
    expect(() => splitEqually(const Money(100), 0), throwsArgumentError);
    expect(() => splitEqually(const Money(-100), 2), throwsArgumentError);
  });
}
