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
    Budgets,
    Instalments,
    Loans,
    Goals,
    GoalEntries,
    Tags,
    TxnTags,
    Receipts,
    HabitDays,
    AwardsEarned,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      // Additive only: user tables are never dropped.
      if (from < 2) {
        await m.addColumn(categories, categories.color);
        await colourCategories();
      }
      if (from < 3) {
        await m.addColumn(goals, goals.priority);
        await m.addColumn(goals, goals.closedDay);
        await m.addColumn(goals, goals.boughtTxn);
        await m.addColumn(goals, goals.boughtHeld);
      }
      if (from < 4) await m.createTable(habitDays);
      if (from < 5) await m.createTable(awardsEarned);
    },
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS txn_day ON txn (local_day)',
      );
      await _indexRefunds();
    },
  );

  /// Twelve colours, handed out in the order the categories are listed.
  Future<void> colourCategories() =>
      customStatement('UPDATE category SET color = sort % 12');

  /// Every listed entry looks its refunds up.
  Future<void> _indexRefunds() => customStatement(
    'CREATE INDEX IF NOT EXISTS txn_refund ON txn (refund_of) '
    'WHERE refund_of IS NOT NULL',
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
