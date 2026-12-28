import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/budgets.dart';
import 'package:kasvo/data/csv_transfer.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/organise.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/period.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

/// The smallest PNG there is.
final png = Uint8List.fromList([
  137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, //
  0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 13, 73, 68, 65, 84,
  120, 156, 99, 248, 255, 255, 63, 0, 5, 254, 2, 254, 167, 53, 129, 132, 0, 0,
  0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
]);

Future<(Harness, String, String)> set() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(1000000),
  );
  return (h, bank, (await h.ledger.categories()).first.id);
}

void main() {
  test('ORG-1 sub-categories roll up', () async {
    final (h, bank, food) = await set();
    final coffee = await h.ledger.addCategory('Coffee', icon: 'food');
    await h.ledger.setParent(coffee, food);
    await h.ledger.addBudget(
      amount: const Money(100000),
      period: BudgetPeriod.month,
      categoryId: food,
    );
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(9000), bank, categoryId: coffee),
    );
    expect((await h.ledger.budgets()).single.spent, const Money(9000));
    expect(await h.ledger.txns(categoryId: food), hasLength(1));
    await h.ledger.removeCategory(
      food,
      moveTo: (await h.ledger.categories()).last.id,
    );
    expect(
      (await h.ledger.categories()).firstWhere((c) => c.id == coffee).parentId,
      isNull,
    );
    await h.db.close();
  });

  test('ORG-2 ORG-6 tags and places', () async {
    final (h, bank, _) = await set();
    final work = await h.ledger.addTag('work');
    expect(await h.ledger.addTag('Work'), work);
    final id = await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(500),
        bank,
        tags: [work],
        place: 'Olive',
      ),
    );
    await h.ledger.updateTxn(id, TxnDraft.expense(const Money(600), bank));
    final t = (await h.ledger.txn(id))!;
    expect((t.place, t.tags.values.single), ('Olive', 'work'));
    expect(await h.ledger.txns(query: 'oli'), hasLength(1));
    expect(await h.ledger.txns(query: 'work'), hasLength(1));
    expect(await h.ledger.places(), ['Olive']);
    final csv = await exportCsv(h.ledger, 'INR');
    expect(csv.split('\n').first, endsWith('place,tags'));
    expect(csv, contains('Olive,work'));
    await h.db.close();
  });

  test('ORG-3 templates', () async {
    final (h, bank, food) = await set();
    final id = await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(14000),
        bank,
        title: 'Office lunch',
        categoryId: food,
        place: 'Canteen',
      ),
    );
    final made = await h.ledger.templateFrom(id);
    await h.ledger.useTemplate(made);
    final all = await h.ledger.txns();
    expect(all, hasLength(2));
    expect((all.first.title, all.first.place), ('Office lunch', 'Canteen'));
    await h.db.close();
  });

  test('ORG-4 a receipt is backed up and restored', () async {
    final (h, bank, _) = await set();
    final id = await h.ledger.addTxn(
      TxnDraft.expense(const Money(500), bank),
    );
    await h.ledger.setReceipt(id, png);
    final file = await makeBackup(h.ledger, 'secret words', rounds: 10);
    await h.ledger.eraseAll();
    expect(await h.ledger.receipt(id), isNull);
    await restoreBackup(h.ledger, file, 'secret words');
    expect(await h.ledger.receipt(id), png);
    await h.db.close();
  });

  testWidgets('ORG-5 ORG-2 add details from quick entry', (t) async {
    final (h, _, _) = await set();
    h.device.photo = png;
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('add')));
    await typeKeys(t, '640');
    await tapAndSettle(t, find.byKey(const Key('details')));
    await t.enterText(find.byKey(const Key('place')), 'Olive');
    await t.enterText(find.byKey(const Key('new-tag')), 'work');
    await tapAndSettle(t, find.byKey(const Key('add-tag')));
    await tapAndSettle(t, find.text('Choose photo'));
    await tapAndSettle(t, find.byKey(const Key('done')));
    await tapAndSettle(t, find.byKey(const Key('save')));
    final saved = (await h.ledger.txns()).single;
    expect((saved.place, saved.tags.values.single), ('Olive', 'work'));
    expect(await h.ledger.receipt(saved.id), png);
  });
}
