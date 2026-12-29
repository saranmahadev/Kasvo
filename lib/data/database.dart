import 'package:drift/drift.dart';

part 'database.g.dart';
part 'tables.dart';

@DriftDatabase(
  tables: [
    Settings,
    Accounts,
    Categories,
    Txns,
    People,
    Shares,
    Settlements,
    Bills,
    SetAsides,
    Budgets,
    Instalments,
    Loans,
    Goals,
    GoalEntries,
    Assets,
    Tags,
    TxnTags,
    Templates,
    Receipts,
    Rates,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      // Additive only: user tables are never dropped.
      if (from < 2) {
        await m.createTable(accounts);
        await m.createTable(categories);
        await m.createTable(txns);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS txn_day ON txn (local_day)',
        );
      }
      if (from < 3) {
        await m.createTable(people);
        await m.createTable(shares);
        await m.createTable(settlements);
        // A schema 1 database got the whole txn table above.
        if (from >= 2) {
          await m.addColumn(txns, txns.myShare);
          await m.addColumn(txns, txns.paidBy);
          await m.addColumn(txns, txns.refundOf);
        }
      }
      if (from < 4) {
        await m.createTable(bills);
        await m.createTable(setAsides);
        if (from >= 2) await m.addColumn(txns, txns.billId);
      }
      if (from < 5 && from >= 2) await m.addColumn(txns, txns.worth);
      if (from < 6) {
        await m.createTable(budgets);
        // Older databases got the whole bill table above.
        if (from >= 4) {
          await m.addColumn(bills, bills.kind);
          await m.addColumn(bills, bills.toAccountId);
        }
        await limitsToBudgets();
      }
      if (from < 7) {
        await m.createTable(instalments);
        await m.createTable(loans);
        if (from >= 2) {
          await m.addColumn(accounts, accounts.creditLimit);
          await m.addColumn(accounts, accounts.statementDay);
          await m.addColumn(accounts, accounts.dueDay);
        }
      }
      if (from < 8) {
        await m.createTable(goals);
        await m.createTable(goalEntries);
        await m.createTable(assets);
      }
      if (from < 9) {
        await m.createTable(tags);
        await m.createTable(txnTags);
        await m.createTable(templates);
        await m.createTable(receipts);
        if (from >= 2) {
          await m.addColumn(categories, categories.parentId);
          await m.addColumn(txns, txns.place);
        }
      }
      if (from < 10) {
        await m.createTable(rates);
        if (from >= 2) {
          await m.addColumn(accounts, accounts.currency);
          await m.addColumn(txns, txns.homeMinor);
          await m.addColumn(txns, txns.toAmount);
          await m.addColumn(txns, txns.origCurrency);
          await m.addColumn(txns, txns.origMinor);
        }
      }
      if (from < 11) await _indexRefunds();
    },
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS txn_day ON txn (local_day)',
      );
      await _indexRefunds();
    },
  );

  /// Every listed entry looks its refunds up.
  Future<void> _indexRefunds() => customStatement(
    'CREATE INDEX IF NOT EXISTS txn_refund ON txn (refund_of) '
    'WHERE refund_of IS NOT NULL',
  );

  /// Category limits from before budgets become monthly budgets.
  Future<void> limitsToBudgets() => customStatement(
    "INSERT OR IGNORE INTO budget (id, amount, period, category_id, carry, "
    "alerts, on_payday, created_day) SELECT 'limit-' || id, limit_minor, "
    "'month', id, 0, 1, 0, date('now', 'localtime') FROM category "
    'WHERE limit_minor > 0 AND deleted_at IS NULL',
  );

  Future<void> putSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<String?> getSetting(String key) async {
    final row = await (select(
      settings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }
}
