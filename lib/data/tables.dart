part of 'database.dart';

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
  BoolColumn get countsSafe => boolean().withDefault(const Constant(true))();
  IntColumn get sort => integer()();
  IntColumn get deletedAt => integer().nullable()();

  /// The category this one sits under.
  TextColumn get parentId => text().nullable()();

  /// Which of the theme's category colours.
  IntColumn get color => integer().withDefault(const Constant(0))();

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

  /// Lower takes its money first.
  IntColumn get priority => integer().withDefault(const Constant(0))();

  /// Set by "I bought it": the day, the purchase and what was held for it.
  TextColumn get closedDay => text().nullable()();
  TextColumn get boughtTxn => text().nullable()();
  IntColumn get boughtHeld => integer().withDefault(const Constant(0))();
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

@DataClassName('ReceiptRow')
class Receipts extends Table {
  @override
  String get tableName => 'receipt';

  TextColumn get txnId => text()();
  BlobColumn get data => blob()();

  @override
  Set<Column> get primaryKey => {txnId};
}

/// Days marked "No spend today".
@DataClassName('HabitDayRow')
class HabitDays extends Table {
  @override
  String get tableName => 'habit_day';

  TextColumn get day => text()();

  @override
  Set<Column> get primaryKey => {day};
}

/// An award once earned, by its id in `domain/awards.dart`.
@DataClassName('AwardRow')
class AwardsEarned extends Table {
  @override
  String get tableName => 'award';

  TextColumn get id => text()();
  TextColumn get earnedDay => text()();
  BoolColumn get seen => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}
