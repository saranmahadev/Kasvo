import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/budgets.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/period.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';
import '../support/upgrade.dart';

Future<(Harness, String, String)> set() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final a = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(5000000),
  );
  final food = (await h.ledger.categories()).first.id;
  return (h, a, food);
}

void main() {
  test('BUD-1 periods', () {
    expect(periodOf(BudgetPeriod.week, testNow), (
      DateTime(2026, 1, 12),
      DateTime(2026, 1, 18),
    ));
    expect(periodOf(BudgetPeriod.month, testNow), (
      DateTime(2026, 1, 1),
      DateTime(2026, 1, 31),
    ));
    expect(
      periodOf(BudgetPeriod.month, testNow, payday: DateTime(2025, 12, 25)),
      (DateTime(2025, 12, 25), DateTime(2026, 1, 24)),
    );
  });

  test('BUD-2 BUD-3 BUD-4 spent, carry-over and pace', () async {
    final (h, a, food) = await set();
    h.now = DateTime(2025, 12, 5);
    final id = await h.ledger.addBudget(
      amount: const Money(310000),
      period: BudgetPeriod.month,
      categoryId: food,
      carry: true,
    );
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(210000), a, categoryId: food),
    );
    h.now = testNow;
    final p = await h.ledger.addPerson('Dev');
    final t = await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(100000),
        a,
        categoryId: food,
        shares: {p: const Money(40000)},
      ),
    );
    await h.ledger.refund(t, const Money(10000), accountId: a);
    await h.ledger.addTxn(TxnDraft.expense(const Money(777), a));
    final b = (await h.ledger.budgets()).single;
    expect(b.id, id);
    expect(b.spent, const Money(50000));
    expect(b.limit, const Money(410000));
    expect(b.left, const Money(360000));
    expect(b.plannedByToday, const Money(158700));
    expect(b.perDay, const Money(18000));
    await h.db.close();
  });

  test('BUD-5 alerts once for each step', () async {
    final (h, a, _) = await set();
    await h.ledger.addBudget(
      amount: const Money(1000),
      period: BudgetPeriod.month,
    );
    await h.ledger.addTxn(TxnDraft.expense(const Money(850), a));
    expect((await h.ledger.takeBudgetAlerts()).single.percent, 80);
    expect(await h.ledger.takeBudgetAlerts(), isEmpty);
    await h.ledger.addTxn(TxnDraft.expense(const Money(200), a));
    final full = (await h.ledger.takeBudgetAlerts()).single;
    expect(full.percent, 100);
    expect('${full.title} ${full.body}', isNot(contains('₹')));
    await h.db.close();
  });

  test('BUD-7 limits become budgets', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => schemaV5(raw, [
          "INSERT INTO category VALUES ('c', 'Food', 'food', 600000, 1, 0, NULL)",
        ]),
      ),
    );
    final row = (await db.select(db.budgets).get()).single;
    expect((row.amount, row.categoryId, row.period), (600000, 'c', 'month'));
    await db.close();
  });

  testWidgets('BUD-6 add a budget and see it on Home', (t) async {
    final (h, a, food) = await set();
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(90000), a, categoryId: food),
    );
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-money')));
    await tapAndSettle(t, find.text('Budgets'));
    await tapAndSettle(t, find.byKey(const Key('add-budget')));
    await t.enterText(find.byKey(const Key('budget-amount')), '1000');
    await tapAndSettle(t, find.byKey(const Key('choice-Food')));
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect((await h.ledger.budgets()).single.categoryId, food);
    await tapAndSettle(t, find.text('Food'));
    expect(find.text('Planned by today'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('tab-home')));
    await t.scrollUntilVisible(find.text('Budgets near the limit'), 200);
    expect(h.device.notified, hasLength(1));
  });

  test('REP-1 REP-2 income and transfers repeat', () async {
    final (h, a, _) = await set();
    final s = await h.ledger.addAccount(
      name: 'Savings',
      type: AccountType.savings,
      opening: Money.zero,
    );
    final pay = await h.ledger.addBill(
      name: 'Salary',
      kind: TxnKind.income,
      amount: const Money(6500000),
      frequency: Frequency.monthly,
      due: DateTime(2026, 1, 13),
      accountId: a,
    );
    expect((await h.ledger.plan()).spendable, const Money(5000000));
    final paid = await h.ledger.payBill(pay, accountId: a);
    expect((await h.ledger.plan()).spendable, const Money(11500000));
    expect((await h.ledger.txns()).single.kind, TxnKind.income);
    await h.ledger.undoPayment(paid);
    expect(await h.ledger.txns(), isEmpty);
    final move = await h.ledger.addBill(
      name: 'Save',
      kind: TxnKind.transfer,
      amount: const Money(300000),
      frequency: Frequency.monthly,
      due: DateTime(2026, 1, 20),
      accountId: a,
      toAccountId: s,
    );
    expect((await h.ledger.plan()).bills, const Money(300000));
    await h.ledger.payBill(move, accountId: a);
    expect((await h.ledger.accounts()).last.balance, const Money(300000));
    await h.db.close();
  });

  test('REP-3 a card payment is not counted twice', () async {
    final (h, a, _) = await set();
    final card = await h.ledger.addAccount(
      name: 'Card',
      type: AccountType.card,
      opening: const Money(100000),
    );
    await h.ledger.addBill(
      name: 'Card payment',
      kind: TxnKind.transfer,
      amount: const Money(100000),
      frequency: Frequency.monthly,
      due: DateTime(2026, 1, 20),
      accountId: a,
      toAccountId: card,
    );
    final plan = await h.ledger.plan();
    expect((plan.bills, plan.cardDue), (Money.zero, const Money(100000)));
    await h.db.close();
  });

  testWidgets('REP-4 Home says Received for income', (t) async {
    final (h, a, _) = await set();
    await h.ledger.addBill(
      name: 'Salary',
      kind: TxnKind.income,
      amount: const Money(100),
      frequency: Frequency.monthly,
      due: DateTime(2026, 1, 13),
      accountId: a,
    );
    await h.start(t);
    await tapAndSettle(t, find.text('Received'));
    expect((await h.ledger.txns()).single.kind, TxnKind.income);
  });
}
