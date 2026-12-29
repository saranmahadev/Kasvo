import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/budgets.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/widget_snapshot.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/period.dart';
import 'package:kasvo/domain/season.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<(Harness, String)> set() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(1000000),
  );
  return (h, bank);
}

void main() {
  test('WID-1 WID-2 the widget snapshot', () async {
    final (h, _) = await set();
    await h.ledger.addBudget(
      amount: const Money(100000),
      period: BudgetPeriod.month,
    );
    await h.deps.load();
    var s = await widgetSnapshot(h.deps);
    expect(s['today.value'], '••••');
    expect(s['budget.note'], isNot(contains('₹')));
    expect(s.values.join(), isNot(contains('₹')));
    await h.ledger.setSetting('widget.amounts', 'yes');
    s = await widgetSnapshot(h.deps);
    expect(s['today.value'], contains('₹'));
    expect(s['budget.value'], '0%');
    expect(s['bill.value'], '—');
    await h.deps.setHideAmounts(true);
    expect((await widgetSnapshot(h.deps))['today.value'], '••••');
    await h.db.close();
  });

  test('SEA-1 greetings', () {
    expect(greeting(DateTime(2027, 1, 15)), 'Happy Pongal');
    expect(greeting(DateTime(2027, 4, 14)), 'Happy Tamil New Year');
    expect(greeting(DateTime(2026, 11, 8)), 'Happy Diwali');
    expect(greeting(DateTime(2027, 3, 3)), isNull);
  });
}
