// Thousands of random operations, checked against a tally kept on the side.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/money.dart';

import '../support/harness.dart';

void main() {
  for (final seed in [1, 7, 2026, 31337]) {
    test('balances and dues add up after random use (seed $seed)', () async {
      final r = Random(seed);
      final h = Harness();
      final ledger = h.ledger;
      await ledger.seedDefaults();
      final accounts = [
        for (final (name, type) in [
          ('Bank', AccountType.bank),
          ('Cash', AccountType.cash),
          ('Card', AccountType.card),
        ])
          await ledger.addAccount(
            name: name,
            type: type,
            opening: Money(r.nextInt(100000)),
          ),
      ];
      final friend = await ledger.addPerson('Friend');
      final tally = {
        for (final a in await ledger.accounts()) a.id: a.balance.minor,
      };
      var owed = 0;
      final undo = <(String, Map<String, int>, int)>[];
      final gone = <(String, Map<String, int>, int)>[];
      String pick() => accounts[r.nextInt(accounts.length)];
      void apply(Map<String, int> change, int debt, int sign) {
        change.forEach((a, v) => tally[a] = tally[a]! + sign * v);
        owed += sign * debt;
      }

      for (var step = 0; step < 250; step++) {
        h.now = h.now.add(Duration(minutes: 1 + r.nextInt(600)));
        final amount = 1 + r.nextInt(500000);
        final a = pick();
        var change = <String, int>{};
        var debt = 0;
        String? id;
        switch (r.nextInt(8)) {
          case 0:
            id = await ledger.addTxn(TxnDraft.expense(Money(amount), a));
            change = {a: -amount};
          case 1:
            id = await ledger.addTxn(TxnDraft.income(Money(amount), a));
            change = {a: amount};
          case 2:
            final b = accounts[(accounts.indexOf(a) + 1) % accounts.length];
            final fee = r.nextInt(100);
            id = await ledger.addTxn(
              TxnDraft.transfer(Money(amount), a, b, fee: Money(fee)),
            );
            change = {a: -amount - fee, b: amount};
          case 3:
            final share = r.nextInt(amount + 1);
            id = await ledger.addTxn(
              TxnDraft.expense(
                Money(amount),
                a,
                shares: {friend: Money(share)},
              ),
            );
            change = {a: -amount};
            debt = share;
          case 4:
            final signed = r.nextBool() ? amount : -amount;
            await ledger.settle(friend, Money(signed), accountId: a);
            apply({a: signed}, -signed, 1);
          case 5 when undo.isNotEmpty:
            final last = undo.removeAt(r.nextInt(undo.length));
            await ledger.deleteTxn(last.$1);
            apply(last.$2, last.$3, -1);
            gone.add(last);
          case 6 when gone.isNotEmpty:
            final back = gone.removeAt(r.nextInt(gone.length));
            await ledger.restoreTxn(back.$1);
            apply(back.$2, back.$3, 1);
            undo.add(back);
          case 7 when undo.isNotEmpty:
            final i = r.nextInt(undo.length);
            final t = (await ledger.txn(undo[i].$1))!;
            if (t.kind != TxnKind.expense || t.isShared) continue;
            await ledger.updateTxn(
              t.id,
              TxnDraft.expense(Money(amount), t.accountId, at: t.at),
            );
            apply(undo[i].$2, 0, -1);
            undo[i] = (t.id, {t.accountId: -amount}, 0);
            apply(undo[i].$2, 0, 1);
          default:
            continue;
        }
        if (id != null) {
          apply(change, debt, 1);
          undo.add((id, change, debt));
        }
      }

      Future<void> check(Ledger l) async {
        expect({
          for (final a in await l.accounts()) a.id: a.balance.minor,
        }, tally);
        expect((await l.people()).single.balance.minor, owed);
      }

      await check(ledger);
      // A backup restored into an empty app says the same.
      final file = await makeBackup(ledger, 'a passphrase', rounds: 10);
      final other = Harness();
      await other.ledger.seedDefaults();
      await restoreBackup(other.ledger, file, 'a passphrase');
      await check(other.ledger);
    });
  }

  test('amounts typed the way people type them', () {
    for (final (text, minor) in [
      ('0', 0),
      ('5.', 500),
      ('0.05', 5),
      ('1,23,456.70', 12345670),
      ('₹ 250', 25000),
      ('Rs.250.50', 25050),
      ('INR 99', 9900),
      ('100/-', 10000),
      ('999999999999.99', 99999999999999),
    ]) {
      expect(Money.tryParse(text)?.minor, minor, reason: text);
    }
    for (final text in [
      '',
      '.',
      '-5',
      '1.234',
      'abc',
      '1e3',
      '9999999999999',
    ]) {
      expect(Money.tryParse(text), isNull, reason: text);
    }
  });
}
