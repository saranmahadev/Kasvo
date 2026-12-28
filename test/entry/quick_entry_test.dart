import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/keypad.dart';
import 'package:kasvo/domain/money.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  test('QE-1 the keypad adds and subtracts', () {
    String type(String keys) =>
        keys.split('').fold('', (s, k) => pressKey(s, k));
    expect(evaluate(type('120+45-10')), const Money(15500));
    expect(evaluate(type('12.50')), const Money(1250));
    expect(type('12.505'), '12.50');
    expect(type('12..5'), '12.5');
    expect(type('5++2'), '5+2');
    expect(type('007'), '7');
    expect(evaluate(type('5+')), const Money(500));
    expect(evaluate(type('5-9')), isNull);
    expect(pressKey('12', '<'), '1');
  });

  Future<(Harness, String)> set() async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final a = await h.ledger.addAccount(
      name: 'Cash',
      type: AccountType.cash,
      opening: const Money(100000),
    );
    return (h, a);
  }

  testWidgets('QE-2 a usual is logged in three taps', (t) async {
    final (h, a) = await set();
    final food = (await h.ledger.categories()).first.id;
    for (var i = 0; i < 2; i++) {
      await h.ledger.addTxn(
        TxnDraft.expense(const Money(2000), a, title: 'Chai', categoryId: food),
      );
    }
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('add')));
    await tapAndSettle(t, find.byKey(const Key('usual-Chai')));
    await tapAndSettle(t, find.byKey(const Key('save')));
    final all = await h.ledger.txns();
    expect(all.length, 3);
    expect((all.first.title, all.first.amount), ('Chai', const Money(2000)));
  });

  test('QE-3 QE-4 category and account are remembered', () async {
    final (h, a) = await set();
    final travel = (await h.ledger.categories())[2].id;
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(1), a, title: 'Metro', categoryId: travel),
    );
    expect(await h.ledger.categoryFor('metro'), travel);
    expect(await h.ledger.lastAccountId(), a);
    await h.db.close();
  });

  testWidgets('QE-5 QE-6 save, see it on Home and undo', (t) async {
    final (h, _) = await set();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('add')));
    await typeKeys(t, '240');
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(find.text('Saved ₹240'), findsOneWidget);
    expect(find.text('Spent today'), findsOneWidget);
    expect(find.text('−₹240'), findsOneWidget);
    await tapAndSettle(t, find.text('Undo'));
    expect(find.text('−₹240'), findsNothing);
    expect(find.text('No expenses yet'), findsOneWidget);
  });
}
