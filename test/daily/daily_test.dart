import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/insights.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/reminders.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<(Harness, String)> set() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final a = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(100000),
  );
  return (h, a);
}

Future<String> category(Harness h, String icon) async =>
    (await h.ledger.categories()).firstWhere((c) => c.icon == icon).id;

void main() {
  test('DAY-1 DAY-2 the inbox gathers jobs', () async {
    final (h, a) = await set();
    final p = await h.ledger.addPerson('Arjun');
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(1000), a, shares: {p: const Money(500)}),
    );
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(77),
        a,
        categoryId: await category(h, 'other'),
      ),
    );
    final income = await h.ledger.addTxn(TxnDraft.income(const Money(500), a));
    await h.ledger.addBill(
      name: 'Rent',
      amount: const Money(100),
      frequency: Frequency.monthly,
      due: DateTime(2026, 1, 14),
    );
    var inbox = await h.ledger.inbox();
    expect(
      (inbox.bills.length, inbox.uncategorised.length, inbox.repayments.length),
      (1, 1, 1),
    );
    await h.ledger.asRepayment(income, p);
    inbox = await h.ledger.inbox();
    expect(inbox.repayments, isEmpty);
    expect((await h.ledger.people()).single.balance, Money.zero);
    await h.db.close();
  });

  test('DAY-3 a balance fix', () async {
    final (h, a) = await set();
    await h.ledger.checkBalance(a, const Money(90000));
    expect((await h.ledger.accounts()).single.balance, const Money(90000));
    expect(await h.ledger.spent(h.ledger.today, h.ledger.today), Money.zero);
    expect((await h.ledger.txns()).single.kind, TxnKind.adjustment);
    expect((await h.ledger.inbox()).unchecked, isEmpty);
    await h.db.close();
  });

  test('DAY-4 limits', () async {
    final (h, a) = await set();
    final food = await category(h, 'food');
    await h.ledger.updateCategory(
      food,
      name: 'Food',
      icon: 'food',
      limit: const Money(1000),
      countsSafe: false,
    );
    for (final (minor, month) in [(400, 12), (1500, 1)]) {
      await h.ledger.addTxn(
        TxnDraft.expense(
          Money(minor),
          a,
          categoryId: food,
          at: DateTime(month == 12 ? 2025 : 2026, month, 5),
        ),
      );
    }
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(100), a, categoryId: food),
    );
    expect((await h.ledger.plan()).spentToday, Money.zero);
    await h.db.close();
  });

  test('DAY-7 reminders say nothing private', () {
    final list = reminderPlan(
      now: testNow,
      checkIn: 21 * 60,
      loggedToday: true,
      billDays: [DateTime(2026, 1, 15)],
    );
    expect(list.first.at.day, isNot(12));
    expect(
      list.where((r) => r.title == 'A bill is due tomorrow').single.at,
      DateTime(2026, 1, 14, 9),
    );
    for (final r in list) {
      expect('${r.title} ${r.body}', isNot(contains(RegExp(r'[₹0-9]'))));
    }
    expect(
      reminderPlan(now: testNow, loggedToday: false, billDays: const []),
      isEmpty,
    );
  });

  testWidgets('DAY-7 turned on from settings', (t) async {
    final (h, _) = await set();
    await h.start(t);
    expect(h.device.reminders, isEmpty);
    await tapAndSettle(t, find.byKey(const Key('settings')));
    await tapAndSettle(t, find.text('Reminders'));
    await tapAndSettle(t, find.text('Evening check-in'));
    expect(h.device.reminders, isNotEmpty);
  });

  testWidgets('DAY-6 worth it, DAY-1 from Home', (t) async {
    final (h, a) = await set();
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(500),
        a,
        title: 'Gadget',
        categoryId: await category(h, 'other'),
      ),
    );
    await h.start(t);
    await tapAndSettle(t, find.textContaining('To review'));
    await tapAndSettle(t, find.text('Gadget'));
    await tapAndSettle(t, find.byKey(const Key('choice-Not worth it')));
    expect((await h.ledger.txns()).single.worth, isFalse);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('tab-activity')));
    await tapAndSettle(t, find.byTooltip('Reports'));
    await t.scrollUntilVisible(
      find.text('Not worth it'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Gadget'), findsOneWidget);
  });

  testWidgets('DAY-8 a shortcut opens quick entry', (t) async {
    final (h, _) = await set();
    h.device.launch = 'add';
    await h.start(t);
    expect(find.text('New expense'), findsOneWidget);
  });
}
