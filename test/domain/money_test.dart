import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/domain/money.dart';

void main() {
  test('FND-3 adds and subtracts exactly', () {
    expect(const Money(10) + const Money(20), const Money(30));
    expect(const Money(100) - const Money(250), const Money(-150));
  });

  test('FND-3 formats INR with Indian grouping', () {
    expect(const Money(60900).format(), '₹609');
    expect(const Money(12345650).format(), '₹1,23,456.50');
    expect(const Money(9621000).format(), '₹96,210');
    expect(const Money(1000000000).format(), '₹1,00,00,000');
    expect(const Money(-19100).format(), '−₹191');
    expect(const Money(5).format(), '₹0.05');
  });

  test('FND-3 formats other currencies in thousands', () {
    expect(const Money(123456789).format(currency: 'USD'), r'$1,234,567.89');
  });
}
