import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/books.dart';
import 'package:kasvo/data/currencies.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/domain/money.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<(Harness, String, String)> set() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(10000000),
  );
  await h.ledger.setRate('THB', 2500000);
  final baht = await h.ledger.addAccount(
    name: 'Baht',
    type: AccountType.wallet,
    opening: const Money(500000),
    currency: 'THB',
  );
  return (h, bank, baht);
}

void main() {
  test('CUR-1 rates', () async {
    final (h, _, _) = await set();
    h.now = DateTime(2026, 3, 1);
    final r = (await h.ledger.rates()).single;
    expect((r.code, r.micros, r.isOld(h.now)), ('THB', 2500000, true));
    await h.db.close();
  });

  test('CUR-2 CUR-3 CUR-4 a foreign account', () async {
    final (h, _, baht) = await set();
    final p = await h.ledger.addPerson('Dev');
    await h.ledger.addTxn(TxnDraft.expense(const Money(120000), baht));
    expect(
      await h.ledger.spent('2026-01-01', '2026-01-31'),
      const Money(300000),
    );
    await h.ledger.setRate('THB', 3000000);
    expect(
      await h.ledger.spent('2026-01-01', '2026-01-31'),
      const Money(300000),
    );
    expect((await h.ledger.txns()).single.spending, const Money(300000));
    final a = (await h.ledger.accounts()).last;
    expect((a.balance, a.home), (const Money(380000), const Money(1140000)));
    expect((await h.ledger.netWorth()).cash, const Money(11140000));
    expect((await h.ledger.plan()).spendable, const Money(10000000));
    await expectLater(
      h.ledger.addTxn(
        TxnDraft.expense(
          const Money(100),
          baht,
          shares: {p: const Money(50)},
        ),
      ),
      throwsArgumentError,
    );
    await h.db.close();
  });

  test('CUR-5 CUR-6 charges and transfers', () async {
    final (h, bank, baht) = await set();
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(304200),
        bank,
        orig: ('THB', const Money(120000)),
      ),
    );
    final t = (await h.ledger.txns()).single;
    expect((t.amount, t.orig), (const Money(304200), ('THB', const Money(120000))));
    await h.ledger.addTxn(TxnDraft.transfer(const Money(250000), bank, baht));
    expect((await h.ledger.accounts()).last.balance, const Money(600000));
    await h.db.close();
  });

  test('BOOK-1 BOOK-2 BOOK-3 books', () async {
    final (h, _, _) = await set();
    await h.deps.load();
    final id = await h.deps.createBook(
      'Studio',
      currency: 'USD',
      copyCategories: true,
    );
    await h.deps.switchBook(id);
    expect(h.deps.currency, 'USD');
    expect(await h.deps.ledger.accounts(), isEmpty);
    expect(await h.deps.ledger.categories(), hasLength(8));
    await h.deps.switchBook('');
    expect(h.deps.currency, 'INR');
    expect(await h.deps.ledger.accounts(), hasLength(2));
    await h.deps.removeBook(id);
    expect((await h.deps.books()).map((b) => b.name), ['Personal']);
  });

  test('BOOK-4 BOOK-5 all books together', () async {
    final (h, _, _) = await set();
    await h.deps.load();
    final id = await h.deps.createBook('Studio', currency: 'USD');
    await h.deps.switchBook(id);
    await h.deps.ledger.addAccount(
      name: 'Till',
      type: AccountType.cash,
      opening: const Money(100),
    );
    final file = await h.deps.backupAllBooks('secret words');
    await h.deps.erase();
    expect(await h.deps.books(), hasLength(1));
    expect(await h.deps.ledger.accounts(), isEmpty);
    await h.deps.restore(file, 'secret words');
    final books = await h.deps.books();
    expect(books.map((b) => b.name), ['Personal', 'Studio']);
    await h.deps.switchBook(books.last.id);
    expect((await h.deps.ledger.accounts()).single.name, 'Till');
  });

  testWidgets('BOOK-2 switching from the screen', (t) async {
    final (h, _, _) = await set();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('settings')));
    await tapAndSettle(t, find.text('Books'));
    await tapAndSettle(t, find.byKey(const Key('add-book')));
    await t.enterText(find.byKey(const Key('book-name')), 'Studio');
    await tapAndSettle(t, find.byKey(const Key('save')));
    await tapAndSettle(t, find.text('Studio'));
    expect(h.deps.bookId, isNotEmpty);
    expect(find.text('Studio'), findsOneWidget);
    expect(find.text('No expenses yet'), findsOneWidget);
  });
}
