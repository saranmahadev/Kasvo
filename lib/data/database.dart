import 'package:drift/drift.dart';

part 'database.g.dart';

class Settings extends Table {
  @override
  String get tableName => 'setting';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('AccountRow')
class Accounts extends Table {
  @override
  String get tableName => 'account';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()();
  IntColumn get opening => integer()();
  BoolColumn get spendable => boolean()();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  /// Card terms.
  IntColumn get creditLimit => integer().nullable()();
  IntColumn get statementDay => integer().nullable()();
  IntColumn get dueDay => integer().nullable()();

  /// Null is the book's own currency.
  TextColumn get currency => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CategoryRow')
class Categories extends Table {
  @override
  String get tableName => 'category';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text()();
  IntColumn get limitMinor => integer().nullable()();
  BoolColumn get countsSafe => boolean().withDefault(const Constant(true))();
  IntColumn get sort => integer()();
  IntColumn get deletedAt => integer().nullable()();

  /// The category this one sits under.
  TextColumn get parentId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TxnRow')
class Txns extends Table {
  @override
  String get tableName => 'txn';

  TextColumn get id => text()();
  TextColumn get kind => text()();
  IntColumn get amount => integer()();
  TextColumn get accountId => text()();
  TextColumn get toAccountId => text().nullable()();
  IntColumn get fee => integer().withDefault(const Constant(0))();
  TextColumn get categoryId => text().nullable()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get note => text().withDefault(const Constant(''))();
  IntColumn get atMs => integer()();
  IntColumn get offsetMin => integer()();
  TextColumn get localDay => text()();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  /// Your part of a shared expense; null means all of it.
  IntColumn get myShare => integer().nullable()();

  /// The person who paid, if not you.
  TextColumn get paidBy => text().nullable()();
  TextColumn get refundOf => text().nullable()();
  TextColumn get billId => text().nullable()();

  /// Whether it was worth it; null if unsaid.
  BoolColumn get worth => boolean().nullable()();

  TextColumn get place => text().withDefault(const Constant(''))();

  /// The value in home money on the day, for another currency's account.
  IntColumn get homeMinor => integer().nullable()();

  /// What arrived, when a transfer changes currency.
  IntColumn get toAmount => integer().nullable()();

  /// The price in another currency, paid from a home account.
  TextColumn get origCurrency => text().nullable()();
  IntColumn get origMinor => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PersonRow')
class People extends Table {
  @override
  String get tableName => 'person';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get createdAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ShareRow')
class Shares extends Table {
  @override
  String get tableName => 'share';

  TextColumn get txnId => text()();
  TextColumn get personId => text()();
  IntColumn get amount => integer()();

  @override
  Set<Column> get primaryKey => {txnId, personId};
}

@DataClassName('SettlementRow')
class Settlements extends Table {
  @override
  String get tableName => 'settlement';

  TextColumn get id => text()();
  TextColumn get personId => text()();

  /// Positive when they pay you.
  IntColumn get amount => integer()();
  TextColumn get accountId => text().nullable()();
  IntColumn get atMs => integer()();
  TextColumn get localDay => text()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BillRow')
class Bills extends Table {
  @override
  String get tableName => 'bill';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get amount => integer()();
  TextColumn get frequency => text()();
  TextColumn get nextDue => text()();
  IntColumn get dayOfMonth => integer()();
  TextColumn get accountId => text().nullable()();
  TextColumn get categoryId => text().nullable()();
  IntColumn get deletedAt => integer().nullable()();

  /// expense, income or transfer.
  TextColumn get kind => text().withDefault(const Constant('expense'))();
  TextColumn get toAccountId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BudgetRow')
class Budgets extends Table {
  @override
  String get tableName => 'budget';

  TextColumn get id => text()();
  IntColumn get amount => integer()();
  TextColumn get period => text()();

  /// Null means everything.
  TextColumn get categoryId => text().nullable()();
  TextColumn get fromDay => text().nullable()();
  TextColumn get toDay => text().nullable()();
  BoolColumn get carry => boolean().withDefault(const Constant(false))();
  BoolColumn get alerts => boolean().withDefault(const Constant(true))();
  BoolColumn get onPayday => boolean().withDefault(const Constant(false))();
  TextColumn get createdDay => text()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('InstalmentRow')
class Instalments extends Table {
  @override
  String get tableName => 'instalment';

  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get txnId => text()();
  TextColumn get name => text()();
  IntColumn get total => integer()();
  IntColumn get months => integer()();

  /// Yearly, in hundredths of a percent.
  IntColumn get rateBp => integer()();
  TextColumn get firstDay => text()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The terms of an account of type loan, which shares its id.
@DataClassName('LoanRow')
class Loans extends Table {
  @override
  String get tableName => 'loan';

  TextColumn get id => text()();
  IntColumn get principal => integer()();
  IntColumn get rateBp => integer()();
  IntColumn get months => integer()();
  IntColumn get emi => integer()();
  TextColumn get nextDue => text()();
  IntColumn get dayOfMonth => integer()();
  TextColumn get payFrom => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('GoalRow')
class Goals extends Table {
  @override
  String get tableName => 'goal';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get target => integer()();
  TextColumn get targetDay => text().nullable()();
  IntColumn get perPayday => integer()();

  /// The account the money sits in.
  TextColumn get accountId => text().nullable()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('GoalEntryRow')
class GoalEntries extends Table {
  @override
  String get tableName => 'goal_entry';

  TextColumn get id => text()();
  TextColumn get goalId => text()();
  IntColumn get amount => integer()();
  TextColumn get day => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('AssetRow')
class Assets extends Table {
  @override
  String get tableName => 'asset';

  TextColumn get id => text()();
  TextColumn get kind => text()();
  TextColumn get name => text()();

  /// The principal of a deposit, or what the person says it is worth.
  IntColumn get value => integer()();
  IntColumn get rateBp => integer()();
  TextColumn get startDay => text().nullable()();
  TextColumn get maturityDay => text().nullable()();
  TextColumn get valuedDay => text()();
  BoolColumn get counted => boolean()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TagRow')
class Tags extends Table {
  @override
  String get tableName => 'tag';

  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TxnTagRow')
class TxnTags extends Table {
  @override
  String get tableName => 'txn_tag';

  TextColumn get txnId => text()();
  TextColumn get tagId => text()();

  @override
  Set<Column> get primaryKey => {txnId, tagId};
}

@DataClassName('TemplateRow')
class Templates extends Table {
  @override
  String get tableName => 'template';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get amount => integer()();
  TextColumn get accountId => text()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get place => text()();

  /// Tag ids, separated by commas.
  TextColumn get tagIds => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ReceiptRow')
class Receipts extends Table {
  @override
  String get tableName => 'receipt';

  TextColumn get txnId => text()();
  BlobColumn get data => blob()();

  @override
  Set<Column> get primaryKey => {txnId};
}

@DataClassName('RateRow')
class Rates extends Table {
  @override
  String get tableName => 'rate';

  TextColumn get code => text()();

  /// Home money for one unit, in millionths.
  IntColumn get micros => integer()();
  TextColumn get day => text()();

  @override
  Set<Column> get primaryKey => {code};
}

@DataClassName('SetAsideRow')
class SetAsides extends Table {
  @override
  String get tableName => 'set_aside';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get amount => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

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
