import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/cards.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/loans.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/loan.dart';
import 'package:kasvo/domain/money.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';
import '../support/upgrade.dart';

Future<(Harness, String, String)> set() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(50000000),
  );
  final card = await h.ledger.addAccount(
    name: 'Card',
    type: AccountType.card,
    opening: Money.zero,
  );
  await h.ledger.setCardTerms(
    card,
    limit: const Money(10000000),
    statementDay: 8,
    dueDay: 28,
  );
  return (h, bank, card);
}

Future<String> spend(Harness h, String card, int minor, DateTime at) =>
    h.ledger.addTxn(TxnDraft.expense(Money(minor), card, at: at));

void main() {
  test('CARD-1 CARD-2 CARD-5 a statement', () async {
    final (h, bank, card) = await set();
    await spend(h, card, 100000, DateTime(2025, 12, 20));
    await spend(h, card, 23100, DateTime(2026, 1, 10));
    await h.ledger.payCard(card, bank, const Money(40000));
    final c = await h.ledger.cardStatus(card);
    expect(c.statementDay, DateTime(2026, 1, 8));
    expect(c.dueDay, DateTime(2026, 1, 28));
    expect(c.due, const Money(60000));
    expect(c.used, const Money(83100));
    expect(c.available, const Money(9916900));
    expect(c.spentSince, const Money(23100));
    expect(await h.ledger.spent('2026-01-12', '2026-01-12'), Money.zero);
    await h.db.close();
  });

  test('CARD-3 CARD-4 an instalment plan', () async {
    final (h, _, card) = await set();
    final t = await spend(h, card, 3600000, DateTime(2025, 12, 1));
    await h.ledger.addInstalment(
      card,
      txnId: t,
      name: 'Phone',
      total: const Money(3600000),
      months: 12,
      rateBp: 0,
      fee: const Money(19900),
      firstStatement: DateTime(2025, 12, 8),
    );
    final c = await h.ledger.cardStatus(card);
    final plan = c.plans.single;
    expect((plan.billed, plan.monthly), (2, const Money(300000)));
    expect(plan.unbilled, const Money(3000000));
    // The fee was billed today, after the statement.
    expect(c.due, const Money(600000));
    expect((await h.ledger.plan()).cardDue, const Money(619900));
    expect(
      await h.ledger.spent('2025-12-01', '2026-01-31'),
      const Money(3619900),
    );
    await h.db.close();
  });

  test('CARD-4 interest is billed once', () async {
    final (h, _, card) = await set();
    final t = await spend(h, card, 1200000, DateTime(2025, 12, 1));
    await h.ledger.addInstalment(
      card,
      txnId: t,
      name: 'TV',
      total: const Money(1200000),
      months: 6,
      rateBp: 1200,
      firstStatement: DateTime(2025, 12, 8),
    );
    await h.ledger.postInterest();
    await h.ledger.postInterest();
    final interest = [
      for (final x in await h.ledger.txns())
        if (x.title.startsWith('Interest')) x,
    ];
    expect(interest.map((x) => x.amount.minor).toList()..sort(), [
      10049,
      12000,
    ]);
    await h.db.close();
  });

  test('LOAN-1 instalment and schedule', () {
    expect(emiFor(50000000, 950, 60), 1050100);
    expect(emiFor(12000000, 1200, 12), 1066200);
    expect(emiFor(1200000, 0, 12), 100000);
    final s = schedule(12000000, 1200, 1066200, DateTime(2026, 2, 5), 5);
    expect((s.first.interest, s.first.principal), (120000, 946200));
    expect(s.length, 12);
    expect(s.last.after, 0);
  });

  test('LOAN-2 LOAN-3 LOAN-4 LOAN-5 a running loan', () async {
    final (h, bank, _) = await set();
    final id = await h.ledger.addLoan(
      name: 'Car loan',
      principal: const Money(12000000),
      rateBp: 1200,
      months: 12,
      firstDue: DateTime(2025, 11, 20),
      payFrom: bank,
    );
    var loan = (await h.ledger.loans()).single;
    expect(loan.paidCount, 2);
    expect(loan.nextDue, '2026-01-20');
    final owed = loan.left;
    expect(owed.minor, lessThan(12000000));
    expect(
      (await h.ledger.accounts()).any((a) => a.type == AccountType.loan),
      isFalse,
    );
    final interest = (owed.minor * 1200 + 60000) ~/ 120000;
    expect((await h.ledger.plan()).bills, const Money(1066200));
    final paid = await h.ledger.payLoan(id);
    loan = (await h.ledger.loans()).single;
    expect(loan.left.minor, owed.minor - (1066200 - interest));
    expect(loan.nextDue, '2026-02-20');
    expect(await h.ledger.spent('2026-01-12', '2026-01-12'), Money(interest));
    await h.ledger.undoLoanPayment(paid);
    expect((await h.ledger.loans()).single.left, owed);
    final months = (await h.ledger.loans()).single.schedule.length;
    await h.ledger.payLoanExtra(id, const Money(3000000));
    loan = (await h.ledger.loans()).single;
    expect(loan.left, owed - const Money(3000000));
    expect(loan.schedule.length, lessThan(months));
    await h.db.close();
  });

  test('CARD-1 an upgrade keeps accounts', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => schemaV5(raw, [
          "INSERT INTO account VALUES ('a', 'Card', 'card', 0, 0, 1, NULL)",
        ]),
      ),
    );
    expect((await db.select(db.accounts).get()).single.creditLimit, isNull);
    await db.close();
  });

  testWidgets('LOAN-6 CARD-2 screens', (t) async {
    final (h, bank, card) = await set();
    await h.ledger.addLoan(
      name: 'Car loan',
      principal: const Money(12000000),
      rateBp: 1200,
      months: 12,
      firstDue: DateTime(2026, 2, 5),
      payFrom: bank,
    );
    await spend(h, card, 100000, DateTime(2025, 12, 20));
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-money')));
    await tapAndSettle(t, find.text('Loans'));
    await tapAndSettle(t, find.text('Car loan'));
    expect(find.text('Still to repay'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    while (find.text('Card').evaluate().isEmpty) {
      await t.drag(find.byType(Scrollable).last, const Offset(0, 200));
      await t.pumpAndSettle();
    }
    await tapAndSettle(t, find.text('Card').first);
    expect(find.text('Statement due'), findsOneWidget);
    await tapAndSettle(t, find.text('Pay statement'));
    await tapAndSettle(t, find.byKey(const Key('pay-confirm')));
    expect((await h.ledger.cardStatus(card)).due, Money.zero);
  });
}
