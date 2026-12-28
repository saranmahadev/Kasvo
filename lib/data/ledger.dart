import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../domain/day.dart';
import '../domain/money.dart';
import 'database.dart';
import 'models.dart';

export 'database.dart' show CategoryRow;
export 'models.dart';

/// The one way in to the records. Listeners reload after every change.
class Ledger extends ChangeNotifier {
  Ledger(this.db, {DateTime Function()? clock, String Function()? newId})
    : clock = clock ?? DateTime.now,
      newId = newId ?? _randomId;

  final AppDatabase db;
  final DateTime Function() clock;
  final String Function() newId;

  String get today => dayOf(clock());
  int get _nowMs => clock().millisecondsSinceEpoch;

  static String _randomId() {
    final r = Random.secure();
    return List.generate(
      16,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> changed() async => notifyListeners();

  Future<String?> setting(String key) => db.getSetting(key);

  Future<void> setSetting(String key, String value) async {
    await db.putSetting(key, value);
    notifyListeners();
  }

  // Accounts

  Future<String> addAccount({
    required String name,
    required AccountType type,
    required Money opening,
    bool? spendable,
  }) async {
    final id = newId();
    await db
        .into(db.accounts)
        .insert(
          AccountsCompanion.insert(
            id: id,
            name: name,
            type: type.name,
            opening: _signed(type, opening),
            spendable:
                spendable ??
                (type != AccountType.savings && type != AccountType.card),
            createdAt: _nowMs,
          ),
        );
    notifyListeners();
    return id;
  }

  /// A card's opening amount is what is owed.
  int _signed(AccountType type, Money opening) =>
      type == AccountType.card ? -opening.minor.abs() : opening.minor;

  Future<void> updateAccount(
    String id, {
    String? name,
    AccountType? type,
    Money? opening,
    bool? spendable,
  }) async {
    final row = await (db.select(
      db.accounts,
    )..where((a) => a.id.equals(id))).getSingle();
    final kind = type ?? AccountType.values.byName(row.type);
    await (db.update(db.accounts)..where((a) => a.id.equals(id))).write(
      AccountsCompanion(
        name: Value.absentIfNull(name),
        type: Value.absentIfNull(type?.name),
        opening: opening == null
            ? const Value.absent()
            : Value(_signed(kind, opening)),
        spendable: Value.absentIfNull(spendable),
      ),
    );
    notifyListeners();
  }

  Future<void> hideAccount(String id) async {
    await (db.update(db.accounts)..where((a) => a.id.equals(id))).write(
      AccountsCompanion(deletedAt: Value(_nowMs)),
    );
    notifyListeners();
  }

  Future<List<AccountView>> accounts() async {
    final rows = await db.customSelect('''
      SELECT a.*, a.opening
        + COALESCE((SELECT SUM(CASE t.kind
              WHEN 'expense' THEN -t.amount
              WHEN 'transfer' THEN -t.amount - t.fee
              ELSE t.amount END)
            FROM txn t WHERE t.account_id = a.id AND t.deleted_at IS NULL), 0)
        + COALESCE((SELECT SUM(t.amount) FROM txn t
            WHERE t.to_account_id = a.id AND t.kind = 'transfer'
              AND t.deleted_at IS NULL), 0) AS balance
      FROM account a WHERE a.deleted_at IS NULL
      ORDER BY a.created_at, a.rowid''').get();
    return [
      for (final r in rows)
        AccountView(
          id: r.read<String>('id'),
          name: r.read<String>('name'),
          type: AccountType.values.byName(r.read<String>('type')),
          opening: Money(r.read<int>('opening')),
          balance: Money(r.read<int>('balance')),
          spendable: r.read<bool>('spendable'),
        ),
    ];
  }

  Future<Money> netBalance() async =>
      (await accounts()).fold<Money>(Money.zero, (sum, a) => sum + a.balance);

  // Categories

  static const _defaults = [
    ('Food', 'food'),
    ('Grocery', 'grocery'),
    ('Travel', 'travel'),
    ('Bills', 'bills'),
    ('Shopping', 'shopping'),
    ('Health', 'health'),
    ('Fun', 'fun'),
    ('Other', otherIcon),
  ];

  /// The category that cannot be removed.
  static const otherIcon = 'other';

  Future<void> seedDefaults() async {
    if ((await db.select(db.categories).get()).isNotEmpty) return;
    for (final (i, (name, icon)) in _defaults.indexed) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: newId(),
              name: name,
              icon: icon,
              sort: i,
            ),
          );
    }
    notifyListeners();
  }

  Future<List<CategoryRow>> categories() =>
      (db.select(db.categories)
            ..where((c) => c.deletedAt.isNull())
            ..orderBy([(c) => OrderingTerm.asc(c.sort)]))
          .get();

  Future<String> addCategory(String name, {required String icon}) async {
    final id = newId();
    final count = (await db.select(db.categories).get()).length;
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: id,
            name: name,
            icon: icon,
            sort: count,
          ),
        );
    notifyListeners();
    return id;
  }

  Future<void> updateCategory(
    String id, {
    required String name,
    required String icon,
  }) async {
    await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(name: Value(name), icon: Value(icon)),
    );
    notifyListeners();
  }

  Future<void> removeCategory(String id, {required String moveTo}) async {
    await db.transaction(() async {
      await (db.update(db.txns)..where((t) => t.categoryId.equals(id))).write(
        TxnsCompanion(categoryId: Value(moveTo)),
      );
      await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(deletedAt: Value(_nowMs)),
      );
    });
    notifyListeners();
  }

  // Transactions

  void _check(TxnDraft d) {
    if (d.kind != TxnKind.adjustment && d.amount.minor <= 0) {
      throw ArgumentError.value(d.amount, 'amount');
    }
    if (d.fee.isNegative) throw ArgumentError.value(d.fee, 'fee');
    if (d.kind == TxnKind.transfer &&
        (d.toAccountId == null || d.toAccountId == d.accountId)) {
      throw ArgumentError('a transfer needs two accounts');
    }
  }

  TxnsCompanion _values(TxnDraft d, DateTime at) => TxnsCompanion(
    kind: Value(d.kind.name),
    amount: Value(d.amount.minor),
    accountId: Value(d.accountId),
    toAccountId: Value(d.kind == TxnKind.transfer ? d.toAccountId : null),
    fee: Value(d.kind == TxnKind.transfer ? d.fee.minor : 0),
    categoryId: Value(d.kind == TxnKind.expense ? d.categoryId : null),
    title: Value(d.title.trim()),
    note: Value(d.note.trim()),
    atMs: Value(at.millisecondsSinceEpoch),
    offsetMin: Value(at.timeZoneOffset.inMinutes),
    localDay: Value(dayOf(at)),
  );

  Future<String> addTxn(TxnDraft d) async {
    _check(d);
    final id = newId();
    await db
        .into(db.txns)
        .insert(
          _values(
            d,
            d.at ?? clock(),
          ).copyWith(id: Value(id), createdAt: Value(_nowMs)),
        );
    notifyListeners();
    return id;
  }

  Future<void> updateTxn(String id, TxnDraft d) async {
    _check(d);
    final old = await txn(id);
    await (db.update(
      db.txns,
    )..where((t) => t.id.equals(id))).write(_values(d, d.at ?? old!.at));
    notifyListeners();
  }

  Future<void> deleteTxn(String id) => _setDeleted(id, _nowMs);
  Future<void> restoreTxn(String id) => _setDeleted(id, null);

  Future<void> _setDeleted(String id, int? at) async {
    await (db.update(db.txns)..where((t) => t.id.equals(id))).write(
      TxnsCompanion(deletedAt: Value(at)),
    );
    notifyListeners();
  }

  Future<TxnView?> txn(String id) async =>
      (await _query(['t.id = ?'], [id], limit: 1)).firstOrNull;

  /// Newest first. Screens pass a window ([from]..[to]) or a [limit].
  Future<List<TxnView>> txns({
    String? from,
    String? to,
    String? query,
    TxnKind? kind,
    String? accountId,
    String? categoryId,
    int? limit,
  }) {
    final where = <String>[];
    final args = <Object>[];
    void add(String clause, List<Object> values) {
      where.add(clause);
      args.addAll(values);
    }

    if (from != null) add('t.local_day >= ?', [from]);
    if (to != null) add('t.local_day <= ?', [to]);
    if (kind != null) add('t.kind = ?', [kind.name]);
    if (categoryId != null) add('t.category_id = ?', [categoryId]);
    if (accountId != null) {
      add('(t.account_id = ? OR t.to_account_id = ?)', [accountId, accountId]);
    }
    final q = query?.trim() ?? '';
    if (q.isNotEmpty) {
      final like = '%${q.replaceAll(',', '')}%';
      add(
        '(t.title LIKE ? OR t.note LIKE ? OR c.name LIKE ? '
        'OR CAST(t.amount / 100 AS TEXT) LIKE ?)',
        [like, like, like, like],
      );
    }
    return _query(where, args, limit: limit);
  }

  Future<List<TxnView>> _query(
    List<String> where,
    List<Object> args, {
    int? limit,
  }) async {
    final rows = await db
        .customSelect(
          '''
      SELECT t.*, a.name AS account_name, b.name AS to_name,
        c.name AS category_name, c.icon AS category_icon
      FROM txn t
      JOIN account a ON a.id = t.account_id
      LEFT JOIN account b ON b.id = t.to_account_id
      LEFT JOIN category c ON c.id = t.category_id
      WHERE ${['t.deleted_at IS NULL', ...where].join(' AND ')}
      ORDER BY t.local_day DESC, t.at_ms DESC, t.rowid DESC
      ${limit == null ? '' : 'LIMIT $limit'}''',
          variables: [for (final a in args) Variable(a)],
        )
        .get();
    return [
      for (final r in rows)
        TxnView(
          id: r.read<String>('id'),
          kind: TxnKind.values.byName(r.read<String>('kind')),
          amount: Money(r.read<int>('amount')),
          fee: Money(r.read<int>('fee')),
          accountId: r.read<String>('account_id'),
          accountName: r.read<String>('account_name'),
          toAccountId: r.readNullable<String>('to_account_id'),
          toAccountName: r.readNullable<String>('to_name'),
          categoryId: r.readNullable<String>('category_id'),
          categoryName: r.readNullable<String>('category_name'),
          categoryIcon: r.readNullable<String>('category_icon'),
          title: r.read<String>('title'),
          note: r.read<String>('note'),
          at: DateTime.fromMillisecondsSinceEpoch(r.read<int>('at_ms')),
          day: r.read<String>('local_day'),
        ),
    ];
  }

  /// Expenses plus transfer fees between two days, inclusive.
  Future<Money> spent(String from, String to) async {
    final r = await db
        .customSelect(
          '''
      SELECT COALESCE(SUM(CASE kind WHEN 'expense' THEN amount
        WHEN 'transfer' THEN fee ELSE 0 END), 0) AS total
      FROM txn WHERE deleted_at IS NULL AND local_day BETWEEN ? AND ?''',
          variables: [Variable(from), Variable(to)],
        )
        .getSingle();
    return Money(r.read<int>('total'));
  }

  Future<List<Usual>> usuals() async {
    final now = clock();
    final rows = await db
        .customSelect(
          '''
      SELECT t.title, t.amount, t.account_id, t.category_id, COUNT(*) AS n
      FROM txn t JOIN account a ON a.id = t.account_id
      WHERE t.deleted_at IS NULL AND a.deleted_at IS NULL
        AND t.kind = 'expense' AND t.title != '' AND t.local_day >= ?
      GROUP BY t.title, t.amount, t.account_id, t.category_id
      HAVING n >= 2 ORDER BY n DESC, MAX(t.at_ms) DESC LIMIT 4''',
          variables: [
            Variable(dayOf(DateTime(now.year, now.month, now.day - 90))),
          ],
        )
        .get();
    return [
      for (final r in rows)
        Usual(
          title: r.read<String>('title'),
          amount: Money(r.read<int>('amount')),
          accountId: r.read<String>('account_id'),
          categoryId: r.readNullable<String>('category_id'),
        ),
    ];
  }

  /// The category used last for [title], ignoring case.
  Future<String?> categoryFor(String title) async {
    final row = await db
        .customSelect(
          '''
      SELECT t.category_id FROM txn t JOIN category c ON c.id = t.category_id
      WHERE t.deleted_at IS NULL AND c.deleted_at IS NULL
        AND lower(t.title) = lower(?)
      ORDER BY t.at_ms DESC, t.rowid DESC LIMIT 1''',
          variables: [Variable(title.trim())],
        )
        .getSingleOrNull();
    return row?.readNullable<String>('category_id');
  }

  /// The account of the newest expense, if it is still there.
  Future<String?> lastAccountId() async {
    final row = await db.customSelect('''
      SELECT t.account_id FROM txn t JOIN account a ON a.id = t.account_id
      WHERE t.deleted_at IS NULL AND a.deleted_at IS NULL AND t.kind = 'expense'
      ORDER BY t.created_at DESC, t.rowid DESC LIMIT 1''').getSingleOrNull();
    return row?.read<String>('account_id');
  }
}
