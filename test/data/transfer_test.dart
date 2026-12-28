import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/csv_transfer.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/csv.dart';
import 'package:kasvo/domain/money.dart';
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

void main() {
  test('DAT-1 quotes, separators and line breaks', () {
    final rows = [
      ['a', 'b, c', 'say "hi"', 'two\nlines', ''],
    ];
    expect(parseCsv(writeCsv(rows)), rows);
    expect(parseCsv('﻿x;y\r\n1;"2;3"\r\n'), [
      ['x', 'y'],
      ['1', '2;3'],
    ]);
  });

  test('DAT-2 export', () async {
    final (h, a) = await set();
    final p = await h.ledger.addPerson('Dev');
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(5000),
        a,
        title: '=cmd()',
        shares: {p: const Money(2500)},
      ),
    );
    await h.ledger.settle(p, const Money(2500), accountId: a);
    final rows = parseCsv(await exportCsv(h.ledger, 'INR'));
    expect(rows.length, 3);
    expect(rows.first.first, 'date');
    expect(rows[1], containsAll(['2026-01-12', 'expense', '50', "'=cmd()"]));
    expect(rows[2], containsAll(['settlement', '25', 'Dev']));
    await h.db.close();
  });

  test('DAT-3 mapping, dates and debit and credit columns', () {
    final rows = parseCsv(
      'Txn Date,Narration,Debit,Credit\n'
      '12/01/2026,Coffee,"1,200.50",\n'
      '13-Jan-2026,Salary,,65000\n'
      'junk,row,,\n',
    );
    final map = guessMapping(rows.first);
    expect((map.date, map.title, map.debit, map.credit), (0, 1, 2, 3));
    final parsed = readRows(rows.skip(1), map, DateOrder.dayFirst);
    expect(parsed.unreadable, 1);
    expect(parsed.rows.map((r) => (r.day.day, r.amount.minor, r.income)), [
      (12, 120050, false),
      (13, 6500000, true),
    ]);
    expect(parseDate('01/13/2026', DateOrder.monthFirst)!.day, 13);
    expect(parseDate('2026-02-01', DateOrder.dayFirst)!.month, 2);
    expect(parseDate('31/02/2026', DateOrder.dayFirst), isNull);
    final signed = readRows(
      [
        ['2026-01-01', 'x', '-5'],
      ],
      const Mapping(date: 0, title: 1, amount: 2),
      DateOrder.dayFirst,
    );
    expect(signed.rows.single.income, isFalse);
  });

  test('DAT-4 duplicates are skipped and an import undone', () async {
    final (h, a) = await set();
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(500),
        a,
        title: 'Tea',
        at: DateTime(2026, 1, 5),
      ),
    );
    final row = ImportRow(
      day: DateTime(2026, 1, 5),
      amount: const Money(500),
      title: 'TEA',
      income: false,
    );
    final done = await importRows(h.ledger, [row, row], accountId: a);
    expect((done.ids.length, done.duplicates), (1, 1));
    await undoImport(h.ledger, done);
    expect((await h.ledger.txns()).length, 1);
    await h.db.close();
  });

  test('DAT-5 DAT-6 backup and restore', () async {
    final (h, a) = await set();
    final p = await h.ledger.addPerson('Dev');
    await h.ledger.addTxn(
      TxnDraft.expense(const Money(900), a, shares: {p: const Money(400)}),
    );
    await h.ledger.addBill(
      name: 'Rent',
      amount: const Money(100),
      frequency: Frequency.monthly,
      due: DateTime(2026, 1, 20),
    );
    await h.deps.lock.setPin('123456');
    final file = await makeBackup(h.ledger, 'correct horse', rounds: 10);
    // Quotes never occur inside the base64 of the encrypted records.
    expect(utf8.decode(file), isNot(contains('"name"')));

    final (other, _) = await set();
    await other.deps.lock.setPin('999999');
    await expectLater(
      restoreBackup(other.ledger, file, 'wrong'),
      throwsA(isA<BackupError>()),
    );
    await expectLater(
      restoreBackup(other.ledger, utf8.encode('{"x":1}'), 'correct horse'),
      throwsA(isA<BackupError>()),
    );
    expect(await other.ledger.people(), isEmpty);

    await restoreBackup(other.ledger, file, 'correct horse');
    expect((await other.ledger.people()).single.balance, const Money(400));
    expect((await other.ledger.bills()).single.name, 'Rent');
    expect((await other.ledger.accounts()).length, 1);
    expect(await other.deps.lock.check('999999'), isTrue, reason: 'PIN kept');
    await h.db.close();
    await other.db.close();
  });

  testWidgets('DAT-3 DAT-4 import a statement', (t) async {
    final (h, _) = await set();
    h.device.picked = utf8.encode('Date,Description,Amount\n05/01/2026,Tea,-5');
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('settings')));
    await tapAndSettle(t, find.text('Import CSV'));
    await tapAndSettle(t, find.text('Choose a file'));
    await tapAndSettle(t, find.text('Import 1 row'));
    expect(find.text('Imported 1'), findsOneWidget);
    expect((await h.ledger.txns()).single.title, 'Tea');
  });

  testWidgets('DAT-2 DAT-5 DAT-7 export, back up and delete', (t) async {
    final (h, _) = await set();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('settings')));
    await tapAndSettle(t, find.text('Export and backup'));
    await tapAndSettle(t, find.text('Export CSV'));
    await t.enterText(find.byKey(const Key('passphrase')), 'long enough');
    await t.enterText(find.byKey(const Key('passphrase-again')), 'long enough');
    await tapAndSettle(t, find.text('Save backup'));
    expect(h.device.saved.keys, [
      'kasvo-2026-01-12.csv',
      'kasvo-2026-01-12.kasvo',
    ]);
    await tapAndSettle(t, find.text('Delete everything'));
    await tapAndSettle(t, find.text('Delete'));
    expect(await h.ledger.accounts(), isEmpty);
    expect(find.text('How do you want to start?'), findsOneWidget);
  });
}
