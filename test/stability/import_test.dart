import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/csv_transfer.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/csv.dart';
import 'package:kasvo/domain/money.dart';

import '../support/harness.dart';

List<ImportRow> read(String file) {
  final table = fromHeader(parseCsv(file));
  final map = guessMapping(table.first, table.skip(1));
  return readRows(table.skip(1), map, DateOrder.dayFirst).rows;
}

void main() {
  test('STAB-22 lines above the header are passed over', () {
    final rows = read(
      'HDFC BANK Ltd\n'
      'Account Holder,Someone\n'
      'Statement From 01/01/2026 to 31/01/2026\n'
      'Date,Narration,Withdrawal Amt.,Deposit Amt.,Closing Balance\n'
      '02/01/2026,TEA,Rs. 250,,1000\n'
      '03/01/2026,PAY,,"Rs.5,000.00",6000\n',
    );
    expect(
      [for (final r in rows) (r.title, r.amount.minor, r.income)],
      [('TEA', 25000, false), ('PAY', 500000, true)],
    );
  });

  test('STAB-22 a Dr/Cr column says which way the money went', () {
    final rows = read(
      'Date,Description,Amount,Dr / Cr\n'
      '02/01/2026,TEA,250,DR\n'
      '03/01/2026,PAY,5000,CR\n',
    );
    expect([for (final r in rows) r.income], [false, true]);
  });

  test('STAB-23 old rows leave the balance as entered', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final bank = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(1000000),
    );
    Future<int> balance() async =>
        (await h.ledger.accounts()).single.balance.minor;
    final rows = [
      ImportRow(
        day: DateTime(2025, 12, 1, 12),
        amount: const Money(800000),
        title: 'Rent',
        income: false,
      ),
      ImportRow(
        day: h.now,
        amount: const Money(5000),
        title: 'Tea',
        income: false,
      ),
    ];
    final done = await importRows(
      h.ledger,
      rows,
      accountId: bank,
      beforeBalance: true,
    );
    // Only today's tea comes off what was entered today.
    expect(await balance(), 995000);
    await undoImport(h.ledger, done);
    expect(await balance(), 1000000);
    expect((await h.ledger.accounts()).single.opening.minor, 1000000);
  });
}
