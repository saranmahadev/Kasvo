import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/money.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  testWidgets('ACC-4 ACC-5 accounts are added from the Money tab', (t) async {
    final h = Harness();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-money')));
    await tapAndSettle(t, find.byKey(const Key('add-account')));
    await t.enterText(find.byKey(const Key('account-name')), 'Salary bank');
    await t.enterText(find.byKey(const Key('account-opening')), '42600');
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(find.text('Salary bank'), findsOneWidget);
    expect(find.text('₹42,600'), findsWidgets);
  });

  testWidgets('TXN-3 TXN-5 TXN-6 activity, detail and undo', (t) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final a = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(100000),
    );
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(24000), a, title: 'Lunch'),
    );
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-activity')));
    expect(find.text('January 2026'), findsOneWidget);
    expect(find.textContaining('Today'), findsOneWidget);
    await tapAndSettle(t, find.text('Lunch'));
    await tapAndSettle(t, find.byKey(const Key('delete')));
    expect(find.text('Lunch'), findsNothing);
    await tapAndSettle(t, find.text('Undo'));
    expect(find.text('Lunch'), findsOneWidget);
  });

  testWidgets('TXN-7 the add button saves an expense', (t) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(100000),
    );
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('add')));
    for (final k in ['2', '4', '0']) {
      await tapAndSettle(t, find.byKey(Key('key-$k')));
    }
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect((await h.ledger.txns()).single.amount, const Money(24000));
  });
}
