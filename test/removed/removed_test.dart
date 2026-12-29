import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/app/deps.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/money.dart';

import '../support/fake_device.dart';
import '../support/harness.dart';

void main() {
  test('REM-1 a foreign account counts only as history', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await h.db
        .into(h.db.accounts)
        .insert(
          AccountsCompanion.insert(
            id: 'usd',
            name: 'Dollars',
            type: 'bank',
            opening: 100000,
            spendable: true,
            createdAt: 0,
            currency: const Value('USD'),
          ),
        );
    await h.ledger.addTxn(TxnDraft.expense(const Money(1000), 'usd'));
    await h.db.customStatement('UPDATE txn SET home_minor = 84000');
    expect(await h.ledger.accounts(), isEmpty);
    expect((await h.ledger.plan()).spendable, Money.zero);
    final entry = (await h.ledger.txns()).single;
    expect(entry.amount, const Money(84000));
    expect(entry.spending, const Money(84000));
    expect(
      await h.ledger.spent(h.ledger.today, h.ledger.today),
      const Money(84000),
    );
  });

  test('REM-2 a backup of several books restores Personal', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await h.ledger.addAccount(
      name: 'Home bank',
      type: AccountType.bank,
      opening: Money.zero,
    );
    final one = await makeBackup(h.ledger, 'a passphrase', rounds: 10);
    final file = utf8.encode(
      jsonEncode({
        'kasvo': 1,
        'books': [
          {'name': 'Personal', 'data': base64Encode(one)},
          {'name': 'Shop', 'data': base64Encode(one)},
        ],
      }),
    );
    final other = Harness();
    await restoreBackup(other.ledger, file, 'a passphrase');
    expect((await other.ledger.accounts()).single.name, 'Home bank');
  });

  test('REM-3 erasing removes leftover book files', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    var cleared = false;
    final deps = Deps(
      ledger: h.ledger,
      device: FakeDevice(),
      deleteLeftovers: () async => cleared = true,
    );
    await deps.erase();
    expect(cleared, isTrue);
  });

  test('REM-4 records of removed features survive a backup', () async {
    final h = Harness();
    await h.db.customStatement(
      "INSERT INTO template (id, name, amount, account_id, place, tag_ids) "
      "VALUES ('t', 'Tea', 100, 'a', '', '')",
    );
    final file = await makeBackup(h.ledger, 'a passphrase', rounds: 10);
    final other = Harness();
    await restoreBackup(other.ledger, file, 'a passphrase');
    final rows = await other.db.select(other.db.templates).get();
    expect(rows.single.name, 'Tea');
  });
}
