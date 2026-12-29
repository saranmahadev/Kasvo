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
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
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

  Future<void> putSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<String?> getSetting(String key) async {
    final row = await (select(
      settings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row?.value;
  }
}
