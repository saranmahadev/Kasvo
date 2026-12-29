import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  test('BL-1 paydays and bill dates', () {
    final jan31 = DateTime(2026, 1, 31);
    expect(
      nextPayday(Cycle.monthly, jan31, DateTime(2026, 2, 1)),
      DateTime(2026, 2, 28),
    );
    expect(
      nextPayday(Cycle.monthly, DateTime(2026, 1, 1), DateTime(2026, 1, 1)),
      DateTime(2026, 2, 1),
    );
    expect(
      nextPayday(Cycle.fortnightly, DateTime(2026, 1, 2), testNow),
      DateTime(2026, 1, 16),
    );
    expect(
      nextPayday(Cycle.irregular, testNow, testNow),
      DateTime(2026, 2, 11),
    );
    expect(
      nextDue(Frequency.monthly, DateTime(2026, 2, 28), 31),
      DateTime(2026, 3, 31),
    );
    expect(
      nextDue(Frequency.yearly, DateTime(2028, 2, 29), 29),
      DateTime(2029, 2, 28),
    );
  });

  Future<(Harness, String)> set() async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final a = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(5000000),
    );
    return (h, a);
  }

  Future<String> rent(Harness h, String account) => h.ledger.addBill(
    name: 'Rent',
    amount: const Money(1800000),
    frequency: Frequency.monthly,
    due: DateTime(2026, 1, 15),
    accountId: account,
  );

  test('BL-2 BL-3 pay, undo and change the amount', () async {
    final (h, a) = await set();
    final id = await rent(h, a);
    final paid = await h.ledger.payBill(id, accountId: a);
    expect((await h.ledger.bills()).single.due, '2026-02-15');
    expect((await h.ledger.txns()).single.label, 'Rent');
    await h.ledger.undoPayment(paid);
    expect((await h.ledger.bills()).single.due, '2026-01-15');
    expect(await h.ledger.txns(), isEmpty);
    await h.ledger.payBill(
      id,
      accountId: a,
      amount: const Money(1900000),
      remember: true,
    );
    expect((await h.ledger.bills()).single.amount, const Money(1900000));
    await h.db.close();
  });

  test('BL-4 BL-5 the daily amount holds back what is due', () async {
    final (h, a) = await set();
    final id = await rent(h, a);
    await h.ledger.addAccount(
      name: 'Card',
      type: AccountType.card,
      opening: const Money(100000),
    );
    final p = await h.ledger.addPerson('Dev');
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(60000),
        '',
        paidBy: p,
        myShare: const Money(60000),
        at: DateTime(2026, 1, 1),
      ),
    );
    final g = await h.ledger.addGoal(
      name: 'Travel',
      target: const Money(300000),
    );
    await h.ledger.addToGoal(g, const Money(300000));
    final plan = await h.ledger.plan();
    // 50,000 − 18,000 rent − 1,000 card − 600 owed − 3,000 for a goal.
    expect(plan.result.free, const Money(2740000));
    expect(plan.result.days, 20);
    expect(plan.result.daily, const Money(137000));
    await h.ledger.payBill(id, accountId: a);
    final after = await h.ledger.plan();
    expect(after.result.daily, plan.result.daily);
    expect(after.result.leftToday, plan.result.leftToday);
    await h.db.close();
  });

  testWidgets('BL-6 BL-7 BL-8 Home, breakdown and affordability', (t) async {
    final (h, a) = await set();
    await rent(h, a);
    await h.start(t);
    expect(find.text('Left to spend today'), findsOneWidget);
    expect(find.text('₹1,600'), findsOneWidget);
    expect(find.textContaining('Rent'), findsOneWidget);
    await tapAndSettle(t, find.text('See how'));
    expect(find.text('−₹18,000'), findsOneWidget);
    await t.enterText(find.byKey(const Key('afford')), '10000');
    await t.pumpAndSettle();
    expect(find.textContaining('₹1,100 a day'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.text('Paid'));
    expect((await h.ledger.bills()).single.due, '2026-02-15');
  });

  testWidgets('BL-9 over today', (t) async {
    final (h, a) = await set();
    await h.ledger.addTxn(TxnDraft.expense(const Money(500000), a));
    await h.start(t);
    expect(find.text('Over today by'), findsOneWidget);
    expect(find.textContaining('a day for the next'), findsOneWidget);
  });
}
