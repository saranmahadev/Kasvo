import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/milestones.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/domain/money.dart';

import '../support/harness.dart';

/// A set-aside as an earlier version stored it.
Future<void> old(Harness h, String id, int amount) => h.db
    .into(h.db.setAsides)
    .insert(
      SetAsidesCompanion.insert(id: id, name: 'Kept aside', amount: amount),
    );

void main() {
  test('SET-9 set-asides become goals and the daily number stays', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(1000000),
    );
    await old(h, 'a', 200000);
    await h.ledger.seedDefaults();
    await h.ledger.seedDefaults();
    final goal = (await h.ledger.goals()).single;
    expect(goal.name, 'Kept aside');
    expect(goal.saved, const Money(200000));
    expect((await h.ledger.plan()).result.free, const Money(800000));
    expect((await h.ledger.newMilestone())?.id, isNot('goal'));
  });

  test('SET-9 an old backup converts as it is restored', () async {
    final h = Harness();
    await old(h, 'a', 200000);
    final file = await makeBackup(h.ledger, 'a passphrase', rounds: 10);
    final other = Harness();
    await restoreBackup(other.ledger, file, 'a passphrase');
    expect((await other.ledger.goals()).single.saved, const Money(200000));
  });
}
