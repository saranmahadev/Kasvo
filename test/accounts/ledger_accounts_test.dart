import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/money.dart';

import '../support/harness.dart';

void main() {
  late Harness h;
  setUp(() async {
    h = Harness();
    await h.ledger.seedDefaults();
  });
  tearDown(() => h.db.close());

  Future<String> bank([int opening = 100000]) => h.ledger.addAccount(
    name: 'Salary bank',
    type: AccountType.bank,
    opening: Money(opening),
  );

  test(
    'ACC-1 an account keeps its name, type, opening and spendable',
    () async {
      await h.ledger.addAccount(
        name: 'Savings',
        type: AccountType.savings,
        opening: const Money(5000),
        spendable: false,
      );
      final a = (await h.ledger.accounts()).single;
      expect(
        (a.name, a.type, a.balance, a.spendable),
        ('Savings', AccountType.savings, const Money(5000), false),
      );
    },
  );

  test(
    'ACC-2 TXN-2 balances follow income, expense, transfer and fee',
    () async {
      final a = await bank();
      final cash = await h.ledger.addAccount(
        name: 'Cash',
        type: AccountType.cash,
        opening: Money.zero,
      );
      await h.ledger.addTxn(TxnDraft.income(const Money(50000), a));
      await h.ledger.addTxn(TxnDraft.expense(const Money(2000), a));
      await h.ledger.addTxn(
        TxnDraft.transfer(const Money(10000), a, cash, fee: const Money(100)),
      );
      final balances = {
        for (final x in await h.ledger.accounts()) x.name: x.balance.minor,
      };
      expect(balances, {'Salary bank': 137900, 'Cash': 10000});
      expect(
        await h.ledger.spent(h.ledger.today, h.ledger.today),
        const Money(2100),
      );
    },
  );

  test('ACC-3 a card owes its opening amount', () async {
    await bank();
    await h.ledger.addAccount(
      name: 'Card',
      type: AccountType.card,
      opening: const Money(30000),
    );
    final all = await h.ledger.accounts();
    expect(all.last.balance, const Money(-30000));
    expect(await h.ledger.netBalance(), const Money(70000));
  });

  test('ACC-5 an account is edited and hidden', () async {
    final a = await bank();
    await h.ledger.updateAccount(a, name: 'HDFC', opening: const Money(1));
    expect((await h.ledger.accounts()).single.name, 'HDFC');
    await h.ledger.hideAccount(a);
    expect(await h.ledger.accounts(), isEmpty);
  });

  test('CAT-1 defaults are created once', () async {
    final first = await h.ledger.categories();
    await h.ledger.seedDefaults();
    expect((await h.ledger.categories()).length, first.length);
    expect(first.map((c) => c.name), contains('Food'));
  });

  test('CAT-2 CAT-3 categories are added, renamed and merged', () async {
    final a = await bank();
    final pets = await h.ledger.addCategory('Pets', icon: 'pets');
    await h.ledger.updateCategory(pets, name: 'Pet care', icon: 'pets');
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(500), a, categoryId: pets),
    );
    final other = (await h.ledger.categories()).firstWhere(
      (c) => c.name == 'Other',
    );
    await h.ledger.removeCategory(pets, moveTo: other.id);
    final txns = await h.ledger.txns();
    expect(txns.single.categoryName, 'Other');
    expect(
      (await h.ledger.categories()).map((c) => c.name),
      isNot(contains('Pet care')),
    );
  });

  test('TXN-1 amounts are positive and transfers need two accounts', () async {
    final a = await bank();
    expect(
      () => h.ledger.addTxn(TxnDraft.expense(Money.zero, a)),
      throwsArgumentError,
    );
    expect(
      () => h.ledger.addTxn(TxnDraft.transfer(const Money(1), a, a)),
      throwsArgumentError,
    );
  });

  test('TXN-4 search and filter', () async {
    final a = await bank();
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(24000), a, title: 'Lunch'),
    );
    await h.ledger.addTxn(
      TxnDraft.income(const Money(100), a, title: 'Interest'),
    );
    Future<List<String>> find({String? query, TxnKind? kind}) async => [
      for (final t in await h.ledger.txns(query: query, kind: kind)) t.title,
    ];
    expect(await find(query: 'lun'), ['Lunch']);
    expect(await find(query: '240'), ['Lunch']);
    expect(await find(kind: TxnKind.income), ['Interest']);
  });

  test('TXN-6 delete and restore', () async {
    final a = await bank();
    final id = await h.ledger.addTxn(TxnDraft.expense(const Money(100), a));
    await h.ledger.deleteTxn(id);
    expect(await h.ledger.txns(), isEmpty);
    expect((await h.ledger.accounts()).single.balance, const Money(100000));
    await h.ledger.restoreTxn(id);
    expect((await h.ledger.txns()).single.id, id);
  });

  test('TXN-8 the local day is stored when made', () async {
    final a = await bank();
    h.now = DateTime(2026, 1, 12, 23, 59);
    await h.ledger.addTxn(TxnDraft.expense(const Money(1), a));
    expect((await h.ledger.txns()).single.day, '2026-01-12');
  });
}
