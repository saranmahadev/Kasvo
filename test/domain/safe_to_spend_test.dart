import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/safe_to_spend.dart';

Money rupees(int r) => Money(r * 100);

SafeToSpend calc({
  int spendable = 44450,
  int bills = 21017,
  int card = 8240,
  int aside = 3000,
  int spentToday = 0,
  DateTime? today,
  DateTime? payday,
}) => safeToSpend(
  spendable: rupees(spendable),
  bills: rupees(bills),
  cardDue: rupees(card),
  setAside: rupees(aside),
  spentToday: rupees(spentToday),
  today: today ?? DateTime(2026, 1, 12),
  payday: payday ?? DateTime(2026, 2, 1),
);

void main() {
  test('FND-5 holds back bills, card dues and set-aside money', () {
    final s = calc();
    expect(s.free, rupees(12193));
    expect(s.days, 20);
    expect(s.daily, rupees(609));
    expect(s.leftToday, rupees(609));
  });

  test('FND-5 does not count today\'s spending twice', () {
    // Balances already fell by 300, so it is added back for the daily amount.
    final s = calc(spendable: 44150, spentToday: 300);
    expect(s.daily, rupees(609));
    expect(s.leftToday, rupees(309));
  });

  test(
    'FND-5 goes negative today but never offers a negative daily amount',
    () {
      expect(calc(spendable: 43650, spentToday: 800).leftToday, rupees(-191));
      final broke = calc(spendable: 1000);
      expect(broke.daily, rupees(0));
    },
  );

  test('FND-5 counts at least one day', () {
    expect(calc(payday: DateTime(2026, 1, 12)).days, 1);
  });
}
