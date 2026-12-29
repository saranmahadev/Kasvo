import '../data/ledger.dart';
import '../data/wealth.dart';
import '../l10n/tr.dart';
import '../data/plan.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';

/// Made-up records for looking around. Erased from Home.
Future<void> loadSample(Ledger ledger) async {
  final now = ledger.clock();
  DateTime ago(int days) => DateTime(now.year, now.month, now.day - days, 13);
  final categories = {for (final c in await ledger.categories()) c.icon: c.id};
  final bank = await ledger.addAccount(
    name: tr('Sample bank'),
    type: AccountType.bank,
    opening: const Money(4260000),
  );
  final cash = await ledger.addAccount(
    name: tr('Cash'),
    type: AccountType.cash,
    opening: const Money(185000),
  );
  final friend = await ledger.addPerson(tr('Arjun'));
  for (final (days, title, minor, icon, account) in [
    (0, tr('Lunch'), 24000, 'food', cash),
    (1, tr('Auto ride'), 6000, 'travel', cash),
    (2, tr('Groceries'), 112000, 'grocery', bank),
    (4, tr('Electricity'), 145000, 'bills', bank),
  ]) {
    await ledger.addTxn(
      TxnDraft.expense(
        Money(minor),
        account,
        title: title,
        categoryId: categories[icon],
        at: ago(days),
      ),
    );
  }
  await ledger.addTxn(
    TxnDraft.expense(
      const Money(200000),
      bank,
      title: tr('Dinner out'),
      categoryId: categories['food'],
      shares: {friend: const Money(100000)},
      at: ago(1),
    ),
  );
  await ledger.addBill(
    name: tr('Rent'),
    amount: const Money(1800000),
    frequency: Frequency.monthly,
    due: DateTime(now.year, now.month, now.day + 3),
    accountId: bank,
    categoryId: categories['bills'],
  );
  final trip = await ledger.addGoal(
    name: tr('Travel'),
    target: const Money(1000000),
    accountId: bank,
  );
  await ledger.addToGoal(trip, const Money(300000));
  await ledger.setSetting('sample', 'yes');
}
