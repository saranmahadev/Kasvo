import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/split.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  test('SH-1 weighted splits add up', () {
    final parts = splitByWeights(const Money(1000), [1, 1, 1]);
    expect(parts.map((p) => p.minor), [334, 333, 333]);
    expect(splitByWeights(const Money(900), [2, 1]).map((p) => p.minor), [
      600,
      300,
    ]);
    expect(() => splitByWeights(const Money(1), [0]), throwsArgumentError);
  });

  Future<(Harness, String, String)> set() async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final a = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(1000000),
    );
    return (h, a, await h.ledger.addPerson('Arjun'));
  }

  Future<int> balance(Harness h) async =>
      (await h.ledger.accounts()).single.balance.minor;
  Future<int> spent(Harness h) async =>
      (await h.ledger.spent(h.ledger.today, h.ledger.today)).minor;
  Future<int> owes(Harness h) async =>
      (await h.ledger.people()).single.balance.minor;

  test('SH-2 SH-4 your share is spending; settling lowers the debt', () async {
    final (h, a, p) = await set();
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(200000),
        a,
        shares: {p: const Money(150000)},
      ),
    );
    expect(
      (await spent(h), await balance(h), await owes(h)),
      (50000, 800000, 150000),
    );
    final s = await h.ledger.settle(p, const Money(50000), accountId: a);
    expect(
      (await spent(h), await balance(h), await owes(h)),
      (50000, 850000, 100000),
    );
    await h.ledger.deleteSettlement(s);
    expect(await owes(h), 150000);
    await h.db.close();
  });

  test('SH-3 someone else paid', () async {
    final (h, a, p) = await set();
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(90000),
        '',
        paidBy: p,
        myShare: const Money(30000),
      ),
    );
    expect(
      (await spent(h), await balance(h), await owes(h)),
      (30000, 1000000, -30000),
    );
    await h.ledger.settle(p, const Money(-30000), accountId: a);
    expect((await balance(h), await owes(h)), (970000, 0));
    expect((await h.ledger.txns()).single.paidByName, 'Arjun');
    await h.db.close();
  });

  test('SH-5 refunds lower spending and cannot exceed the amount', () async {
    final (h, a, _) = await set();
    final id = await h.ledger.addTxn(TxnDraft.expense(const Money(1000), a));
    await h.ledger.refund(id, const Money(400), accountId: a);
    expect((await spent(h), await balance(h)), (600, 999400));
    await expectLater(
      h.ledger.refund(id, const Money(700), accountId: a),
      throwsArgumentError,
    );
    await h.ledger.deleteTxn(id);
    expect((await spent(h), await balance(h)), (0, 1000000));
    await h.db.close();
  });

  testWidgets('SH-6 SH-7 settle and remind from the Shared tab', (t) async {
    final (h, a, p) = await set();
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(100000), a, shares: {p: const Money(50000)}),
    );
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-shared')));
    expect(find.text('₹500'), findsWidgets);
    await tapAndSettle(t, find.text('Arjun'));
    await tapAndSettle(t, find.byKey(const Key('remind')));
    await tapAndSettle(t, find.text('Share message'));
    expect(h.device.shared.single, contains('₹500'));
    await t.pageBack();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('settle')));
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(await owes(h), 0);
  });

  testWidgets('SH-2 split from quick add', (t) async {
    final (h, _, _) = await set();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('add')));
    await typeKeys(t, '900');
    await tapAndSettle(t, find.byKey(const Key('split')));
    await tapAndSettle(t, find.byKey(const Key('with-Arjun')));
    await tapAndSettle(t, find.byKey(const Key('split-done')));
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(await owes(h), 45000);
    expect(await spent(h), 45000);
  });

  testWidgets('SH-2 split an expense already logged', (t) async {
    final (h, a, _) = await set();
    await h.ledger.addTxn(TxnDraft.expense(const Money(1000), a, title: 'Cab'));
    await h.start(t);
    await tapAndSettle(t, find.text('Cab'));
    await tapAndSettle(t, find.text('Split'));
    await tapAndSettle(t, find.byKey(const Key('with-Arjun')));
    await tapAndSettle(t, find.byKey(const Key('split-done')));
    expect(await owes(h), 500);
  });
}
