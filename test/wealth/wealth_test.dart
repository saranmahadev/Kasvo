import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<(Harness, String, String)> set() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(20000000),
  );
  final savings = await h.ledger.addAccount(
    name: 'Savings',
    type: AccountType.savings,
    opening: const Money(5000000),
  );
  await h.ledger.setPayday(Cycle.monthly, DateTime(2026, 1, 1));
  return (h, bank, savings);
}

void main() {
  test('GOAL-1 GOAL-2 GOAL-3 goals', () async {
    final (h, bank, savings) = await set();
    final id = await h.ledger.addGoal(
      name: 'Goa',
      target: const Money(4000000),
      by: DateTime(2026, 5, 1),
      perPayday: const Money(300000),
      accountId: bank,
    );
    final held = await h.ledger.addGoal(
      name: 'Emergency',
      target: const Money(10000000),
      accountId: savings,
    );
    await h.ledger.addToGoal(id, const Money(2000000));
    await h.ledger.addToGoal(id, const Money(-200000));
    await h.ledger.addToGoal(held, const Money(4500000));
    final g = (await h.ledger.goals()).first;
    expect(g.saved, const Money(1800000));
    // Paydays 1 February to 1 May.
    expect(g.paydays, 4);
    expect(g.needed, const Money(550000));
    expect(g.reaches, const Money(3000000));
    expect((await h.ledger.plan()).goalsHeld, const Money(1800000));
    await expectLater(
      h.ledger.addToGoal(id, const Money(-9900000)),
      throwsArgumentError,
    );
    await h.db.close();
  });

  test('WEA-3 net worth', () async {
    final (h, bank, _) = await set();
    await h.ledger.addAccount(
      name: 'Card',
      type: AccountType.card,
      opening: const Money(800000),
    );
    final p = await h.ledger.addPerson('Dev');
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(100000),
        bank,
        shares: {p: const Money(50000)},
      ),
    );
    final n = await h.ledger.netWorth();
    expect(n.cash, const Money(24900000));
    expect(n.owedToYou, const Money(50000));
    expect(n.cards, const Money(800000));
    expect(n.total, const Money(24150000));
    expect(n.history, hasLength(6));
    expect(n.history.last.$2, n.total);
    await h.db.close();
  });

  testWidgets('WEA-4 GOAL-1 screens', (t) async {
    final (h, _, _) = await set();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-money')));
    await tapAndSettle(t, find.text('Goals'));
    await tapAndSettle(t, find.byKey(const Key('add-goal')));
    await t.enterText(find.byKey(const Key('goal-name')), 'Goa');
    await t.enterText(find.byKey(const Key('goal-target')), '40000');
    await tapAndSettle(t, find.byKey(const Key('save')));
    await tapAndSettle(t, find.text('Goa'));
    await t.enterText(find.byKey(const Key('goal-money')), '500');
    await tapAndSettle(t, find.text('Add money'));
    expect((await h.ledger.goals()).single.saved, const Money(50000));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView).first, const Offset(0, 1500));
    await t.pumpAndSettle();
    await tapAndSettle(t, find.text('Net worth'));
    expect(find.text('Bank and cash'), findsOneWidget);
  });
}
