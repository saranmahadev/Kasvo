import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/schedule.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<(Harness, String)> set(
  WidgetTester t, {
  int opening = 100000,
  bool start = true,
}) async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: Money(opening),
  );
  if (start) await h.start(t);
  return (h, bank);
}

Future<int> balance(Harness h, String id) async =>
    (await h.ledger.accounts()).firstWhere((a) => a.id == id).balance.minor;

Future<void> openAccount(WidgetTester t) async {
  await tapAndSettle(t, find.byKey(const Key('tab-money')));
  final rows = find.widgetWithText(ListTile, 'Bank');
  while (rows.evaluate().isEmpty) {
    await t.drag(find.byType(Scrollable).last, const Offset(0, -200));
    await t.pumpAndSettle();
  }
  await tapAndSettle(t, rows.first);
}

void main() {
  testWidgets('STAB-1 a balance below zero stays below zero', (t) async {
    final (h, bank) = await set(t, opening: 0);
    await h.ledger.addTxn(TxnDraft.expense(const Money(50000), bank));
    await openAccount(t);
    await tapAndSettle(t, find.text('Check balance'));
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(await balance(h, bank), -50000);
  });

  testWidgets('STAB-2 hiding asks first and can be restored', (t) async {
    final (h, bank) = await set(t);
    await openAccount(t);
    await tapAndSettle(t, find.byKey(const Key('hide-account')));
    expect(await h.ledger.accounts(), hasLength(1));
    await tapAndSettle(t, find.byKey(const Key('confirm')));
    expect(await h.ledger.accounts(), isEmpty);
    await tapAndSettle(t, find.byKey(const Key('tab-home')));
    await tapAndSettle(t, find.byKey(const Key('profile')));
    await tapAndSettle(t, find.text('Hidden accounts'));
    await t.scrollUntilVisible(
      find.byKey(const Key('restore-Bank')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapAndSettle(t, find.byKey(const Key('restore-Bank')));
    expect((await h.ledger.accounts()).single.id, bank);
  });

  testWidgets('STAB-2 STAB-3 a bill never pays from a hidden account, once', (
    t,
  ) async {
    final (h, bank) = await set(t, start: false);
    final cash = await h.ledger.addAccount(
      name: 'Cash',
      type: AccountType.cash,
      opening: const Money(500000),
    );
    await h.ledger.addBill(
      name: 'Rent',
      amount: const Money(10000),
      frequency: Frequency.monthly,
      due: h.now,
      accountId: bank,
    );
    await h.ledger.hideAccount(bank);
    await h.start(t);
    await t.ensureVisible(find.text('Paid').first);
    await t.pump();
    await t.tap(find.text('Paid').first);
    await t.tap(find.text('Paid').first);
    await t.pumpAndSettle();
    final paid = await h.ledger.txns();
    expect(paid.single.accountId, cash);
  });

  testWidgets('STAB-4 a friend paid and you were not part of it', (t) async {
    final (h, _) = await set(t, start: false);
    await h.ledger.addPerson('Arjun');
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('add')));
    await typeKeys(t, '300');
    await tapAndSettle(t, find.byKey(const Key('split')));
    await tapAndSettle(t, find.text('Arjun').last);
    await tapAndSettle(t, find.text('I am part of it'));
    expect(find.textContaining('your share ₹0'), findsOneWidget);
  });

  testWidgets('STAB-5 not below the refund', (t) async {
    final (h, bank) = await set(t);
    final id = await h.ledger.addTxn(
      TxnDraft.expense(const Money(50000), bank, title: 'Shoes'),
    );
    await h.ledger.refund(id, const Money(50000), accountId: bank);
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('tab-activity')));
    await tapAndSettle(t, find.text('Shoes').first);
    await tapAndSettle(t, find.text('Edit'));
    await t.enterText(
      find.descendant(
        of: find.byKey(const Key('amount')),
        matching: find.byType(TextField),
      ),
      '100',
    );
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect((await h.ledger.txn(id))!.amount.minor, 50000);
  });

  test('STAB-6 a refund deleted earlier stays deleted', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final bank = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: Money.zero,
    );
    final id = await h.ledger.addTxn(
      TxnDraft.expense(const Money(50000), bank),
    );
    await h.ledger.refund(id, const Money(10000), accountId: bank);
    await h.ledger.refund(id, const Money(5000), accountId: bank);
    final first = (await h.ledger.txns()).firstWhere(
      (t) => t.amount.minor == 10000,
    );
    await h.ledger.deleteTxn(first.id);
    h.now = h.now.add(const Duration(seconds: 1));
    await h.ledger.deleteTxn(id);
    await h.ledger.restoreTxn(id);
    expect((await h.ledger.txn(id))!.refunded.minor, 5000);
  });

  test('STAB-7 STAB-8 STAB-9 edits keep what was not touched', () async {
    final h = Harness(now: DateTime(2026, 1, 31, 10));
    await h.ledger.seedDefaults();
    final bank = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: Money.zero,
    );
    final categories = await h.ledger.categories();
    final food = categories.first.id, other = categories.last.id;
    final bill = await h.ledger.addBill(
      name: 'Rent',
      amount: const Money(100),
      frequency: Frequency.monthly,
      due: DateTime(2026, 1, 31),
      accountId: bank,
      categoryId: food,
    );
    await h.ledger.payBill(bill, accountId: bank);
    var b = (await h.ledger.bills()).single;
    await h.ledger.updateBill(
      bill,
      name: 'House rent',
      amount: b.amount,
      frequency: b.frequency,
      due: DateTime.parse(b.due),
      accountId: bank,
      categoryId: food,
    );
    b = (await h.ledger.bills()).single;
    expect(b.dayOfMonth, 31);
    await h.ledger.removeCategory(food, moveTo: other);
    expect((await h.ledger.bills()).single.categoryId, other);
  });

  test('STAB-13 rename and remove a person', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final bank = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: Money.zero,
    );
    final id = await h.ledger.addPerson('Arjnu');
    await h.ledger.renamePerson(id, ' Arjun ');
    expect((await h.ledger.people()).single.name, 'Arjun');
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(200), bank, shares: {id: const Money(100)}),
    );
    await expectLater(h.ledger.removePerson(id), throwsStateError);
    await h.ledger.settle(id, const Money(100), accountId: bank);
    await h.ledger.removePerson(id);
    expect(await h.ledger.people(), isEmpty);
  });

  testWidgets('STAB-10 erasing from the lock screen asks', (t) async {
    final (h, _) = await set(t, start: false);
    await h.deps.lock.setPin('123456');
    await h.start(t);
    await tapAndSettle(t, find.text('Forgot PIN?'));
    await tapAndSettle(t, find.text('Erase everything'));
    expect(await h.ledger.accounts(), hasLength(1));
    await tapAndSettle(t, find.byKey(const Key('confirm')));
    expect(await h.ledger.accounts(), isEmpty);
  });

  testWidgets('STAB-11 currency change is confirmed', (t) async {
    final (h, _) = await set(t);
    await tapAndSettle(t, find.byKey(const Key('profile')));
    await t.scrollUntilVisible(
      find.text('USD'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapAndSettle(t, find.text('USD'));
    expect(h.deps.currency, 'INR');
    await tapAndSettle(t, find.byKey(const Key('confirm')));
    expect(h.deps.currency, 'USD');
  });

  testWidgets('STAB-12 erasing keeps language and sounds', (t) async {
    final (h, _) = await set(t);
    await h.deps.setLanguage('ta');
    await h.deps.setSounds(false);
    await h.deps.erase();
    expect(h.deps.languageCode.value, 'ta');
    expect(await h.ledger.setting('cue.sound'), 'off');
    await h.deps.setLanguage('en');
    await t.pumpAndSettle();
  });
}
