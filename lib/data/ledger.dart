import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'currencies.dart';
import 'database.dart';
import 'models.dart';

export 'database.dart' show CategoryRow, PersonRow;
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

  /// Removes every record, then the default categories are made again.
  Future<void> eraseAll() async {
    await db.transaction(() async {
      for (final table in db.allTables) {
        await db.delete(table).go();
      }
    });
    await seedDefaults();
    notifyListeners();
  }

  // Accounts

  Future<String> addAccount({
    required String name,
    required AccountType type,
    required Money opening,
    bool? spendable,
    String? currency,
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
            currency: Value(currency),
          ),
        );
    notifyListeners();
    return id;
  }

  /// The opening amount of a card or loan is what is owed.
  int _signed(AccountType type, Money opening) =>
      type == AccountType.card || type == AccountType.loan
      ? -opening.minor.abs()
      : opening.minor;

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

  /// Moves the starting balance by [minor], whatever kind of account.
  Future<void> shiftOpening(String id, int minor) async {
    if (minor == 0) return;
    await db.customUpdate(
      'UPDATE account SET opening = opening + ? WHERE id = ?',
      variables: [Variable(minor), Variable(id)],
      updates: {db.accounts},
    );
    notifyListeners();
  }

  Future<void> hideAccount(String id) async {
    await (db.update(db.accounts)..where((a) => a.id.equals(id))).write(
      AccountsCompanion(deletedAt: Value(_nowMs)),
    );
    notifyListeners();
  }

  Future<void> unhideAccount(String id) async {
    await (db.update(db.accounts)..where((a) => a.id.equals(id))).write(
      const AccountsCompanion(deletedAt: Value(null)),
    );
    notifyListeners();
  }

  Future<List<AccountRow>> hiddenAccounts() =>
      (db.select(db.accounts)..where((a) => a.deletedAt.isNotNull())).get();

  /// Loans are left out unless asked for: nothing is paid from one. [asOf]
  /// counts only what happened up to that day.
  Future<List<AccountView>> accounts({
    bool loans = false,
    bool homeOnly = false,
    String? asOf,
  }) async {
    // A day far past every record, when no day is asked for.
    final until = asOf ?? '9999-12-31';
    final rows = await db
        .customSelect(
          '''
      SELECT a.*, a.opening
        + COALESCE((SELECT SUM(CASE t.kind
              WHEN 'expense' THEN -t.amount
              WHEN 'transfer' THEN -t.amount - t.fee
              ELSE t.amount END)
            FROM txn t WHERE t.account_id = a.id AND t.deleted_at IS NULL
              AND t.local_day <= ?1), 0)
        + COALESCE((SELECT SUM(COALESCE(t.to_amount, t.amount)) FROM txn t
            WHERE t.to_account_id = a.id AND t.kind = 'transfer'
              AND t.deleted_at IS NULL AND t.local_day <= ?1), 0)
        + COALESCE((SELECT SUM(s.amount) FROM settlement s
            WHERE s.account_id = a.id AND s.deleted_at IS NULL
              AND s.local_day <= ?1), 0) AS balance
      FROM account a WHERE a.deleted_at IS NULL
      ORDER BY a.created_at, a.rowid''',
          variables: [Variable(until)],
        )
        .get();
    final rate = {for (final r in await rates()) r.code: r.micros};
    return [
      for (final r in rows)
        if ((loans || r.read<String>('type') != AccountType.loan.name) &&
            (!homeOnly || r.readNullable<String>('currency') == null))
          AccountView(
            id: r.read<String>('id'),
            name: r.read<String>('name'),
            type: AccountType.values.byName(r.read<String>('type')),
            opening: Money(r.read<int>('opening')),
            balance: Money(r.read<int>('balance')),
            spendable: r.read<bool>('spendable'),
            currency: r.readNullable<String>('currency'),
            home: rate[r.readNullable<String>('currency')] == null
                ? null
                : convert(
                    Money(r.read<int>('balance')),
                    rate[r.readNullable<String>('currency')]!,
                  ),
          ),
    ];
  }

  Future<Money> netBalance() async =>
      (await accounts(loans: true))
          .fold<Money>(Money.zero, (sum, a) => sum + a.home);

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

  static List<String> get defaultNames => [
    for (final (name, _) in _defaults) name,
  ];

  /// Set-asides are gone: each one left over becomes a full goal of the same
  /// name, so the money stays held and the daily number does not move.
  Future<void> convertSetAsides() => db.transaction(() async {
    final left = await (db.select(
      db.setAsides,
    )..where((s) => s.deletedAt.isNull())).get();
    for (final a in left) {
      final id = 'aside-${a.id}';
      await db
          .into(db.goals)
          .insertOnConflictUpdate(
            GoalsCompanion.insert(
              id: id,
              name: a.name,
              target: a.amount,
              perPayday: 0,
            ),
          );
      await db
          .into(db.goalEntries)
          .insertOnConflictUpdate(
            GoalEntriesCompanion.insert(
              id: id,
              goalId: id,
              amount: a.amount,
              day: today,
            ),
          );
      await (db.update(db.setAsides)..where((s) => s.id.equals(a.id))).write(
        SetAsidesCompanion(deletedAt: Value(clock().millisecondsSinceEpoch)),
      );
    }
  });

  Future<void> seedDefaults() async {
    await convertSetAsides();
    if ((await db.select(db.categories).get()).isNotEmpty) return;
    for (final (i, (name, icon)) in _defaults.indexed) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: newId(),
              name: tr(name),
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

  /// Puts [ids] first, keeping the rest in their order.
  Future<void> preferCategories(List<String> ids) async {
    final all = await categories();
    final ordered = [
      for (final c in all)
        if (ids.contains(c.id)) c,
      for (final c in all)
        if (!ids.contains(c.id)) c,
    ];
    await db.transaction(() async {
      for (final (i, c) in ordered.indexed) {
        await (db.update(db.categories)..where((x) => x.id.equals(c.id))).write(
          CategoriesCompanion(sort: Value(i)),
        );
      }
    });
    notifyListeners();
  }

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
    Money? limit,
    bool? countsSafe,
  }) async {
    await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name),
        icon: Value(icon),
        countsSafe: Value.absentIfNull(countsSafe),
      ),
    );
    if (limit != null) await _setMonthlyBudget(id, limit);
    notifyListeners();
  }

  /// The category form's shortcut to a monthly budget; zero removes it.
  Future<void> _setMonthlyBudget(String categoryId, Money limit) async {
    final row =
        await (db.select(db.budgets)
              ..where(
                (b) =>
                    b.categoryId.equals(categoryId) &
                    b.period.equals('month') &
                    b.deletedAt.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    if (row == null) {
      if (limit.minor <= 0) return;
      await db
          .into(db.budgets)
          .insert(
            BudgetsCompanion.insert(
              id: newId(),
              amount: limit.minor,
              period: 'month',
              categoryId: Value(categoryId),
              createdDay: today,
            ),
          );
    } else {
      await (db.update(db.budgets)..where((b) => b.id.equals(row.id))).write(
        limit.minor > 0
            ? BudgetsCompanion(amount: Value(limit.minor))
            : BudgetsCompanion(deletedAt: Value(_nowMs)),
      );
    }
  }

  Future<void> removeCategory(String id, {required String moveTo}) async {
    await db.transaction(() async {
      await (db.update(db.txns)..where((t) => t.categoryId.equals(id))).write(
        TxnsCompanion(categoryId: Value(moveTo)),
      );
      await (db.update(db.bills)..where((b) => b.categoryId.equals(id))).write(
        BillsCompanion(categoryId: Value(moveTo)),
      );
      await (db.update(db.templates)..where((t) => t.categoryId.equals(id)))
          .write(TemplatesCompanion(categoryId: Value(moveTo)));
      await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(deletedAt: Value(_nowMs)),
      );
      await (db.update(db.categories)..where((c) => c.parentId.equals(id)))
          .write(const CategoriesCompanion(parentId: Value(null)));
    });
    notifyListeners();
  }

  // Transactions

  void _check(TxnDraft d) {
    if (d.kind != TxnKind.adjustment && d.amount.minor <= 0) {
      throw ArgumentError.value(d.amount, 'amount');
    }
    if (d.fee.isNegative) throw ArgumentError.value(d.fee, 'fee');
    if (d.paidBy == null && d.accountId.isEmpty) {
      throw ArgumentError('no account');
    }
    if (d.kind == TxnKind.transfer &&
        (d.toAccountId == null || d.toAccountId == d.accountId)) {
      throw ArgumentError('a transfer needs two accounts');
    }
  }

  /// Your part of a shared expense, or null if it is all yours.
  int? _myShare(TxnDraft d) {
    if (d.kind != TxnKind.expense) return null;
    if (d.paidBy != null) {
      final mine = (d.myShare ?? d.amount).minor;
      if (mine < 0 || mine > d.amount.minor) throw ArgumentError('bad share');
      return mine;
    }
    if (d.shares.isEmpty) return null;
    final others = d.shares.values.fold(0, (a, b) => a + b.minor);
    if (others > d.amount.minor || d.shares.values.any((v) => v.isNegative)) {
      throw ArgumentError('the split is more than the amount');
    }
    return d.amount.minor - others;
  }

  Future<void> _writeShares(String txnId, TxnDraft d) async {
    await (db.delete(db.shares)..where((s) => s.txnId.equals(txnId))).go();
    if (d.kind != TxnKind.expense || d.paidBy != null) return;
    for (final MapEntry(key: person, value: amount) in d.shares.entries) {
      await db
          .into(db.shares)
          .insert(
            SharesCompanion.insert(
              txnId: txnId,
              personId: person,
              amount: amount.minor,
            ),
          );
    }
  }

  TxnsCompanion _values(TxnDraft d, DateTime at) => TxnsCompanion(
    kind: Value(d.kind.name),
    amount: Value(d.amount.minor),
    accountId: Value(d.paidBy == null ? d.accountId : ''),
    myShare: Value(_myShare(d)),
    paidBy: Value(d.kind == TxnKind.expense ? d.paidBy : null),
    refundOf: Value(d.refundOf),
    billId: Value(d.billId),
    toAccountId: Value(d.kind == TxnKind.transfer ? d.toAccountId : null),
    fee: Value(d.kind == TxnKind.transfer ? d.fee.minor : 0),
    categoryId: Value(d.kind == TxnKind.expense ? d.categoryId : null),
    title: Value(d.title.trim()),
    note: Value(d.note.trim()),
    atMs: Value(at.millisecondsSinceEpoch),
    offsetMin: Value(at.timeZoneOffset.inMinutes),
    localDay: Value(dayOf(at)),
    place: d.place == null ? const Value.absent() : Value(d.place!.trim()),
  );

  Future<String?> _currencyOf(String? accountId) async => accountId == null
      ? null
      : (await (db.select(
          db.accounts,
        )..where((a) => a.id.equals(accountId))).getSingleOrNull())?.currency;

  Future<int> _rateOf(String code) async {
    final r = await (db.select(
      db.rates,
    )..where((r) => r.code.equals(code))).getSingleOrNull();
    if (r == null) throw ArgumentError('no rate for $code');
    return r.micros;
  }

  /// The home value and arriving amount of an entry. [old] is the entry being
  /// edited, whose rate is kept.
  Future<TxnsCompanion> _money(TxnDraft d, TxnView? old) async {
    final from = await _currencyOf(d.paidBy == null ? d.accountId : null);
    final to = await _currencyOf(
      d.kind == TxnKind.transfer ? d.toAccountId : null,
    );
    if (from != null && (d.shares.isNotEmpty || d.paidBy != null)) {
      throw ArgumentError('another currency cannot be split');
    }
    Money? home;
    if (from != null) {
      home =
          d.homeAmount ??
          (old != null &&
                  old.accountId == d.accountId &&
                  old.homeAmount != null &&
                  old.amount.minor != 0
              ? old.toHome(d.amount)
              : convert(d.amount, await _rateOf(from)));
    }
    Money? arrives;
    if (d.kind == TxnKind.transfer && from != to) {
      final value = home ?? d.amount;
      arrives =
          d.toAmount ??
          (to == null
              ? value
              : Money(value.minor * 1000000 ~/ await _rateOf(to)));
    }
    return TxnsCompanion(
      homeMinor: Value(home?.minor),
      toAmount: Value(arrives?.minor),
      origCurrency: Value(d.orig?.$1),
      origMinor: Value(d.orig?.$2.minor),
    );
  }

  Future<void> _insert(TxnDraft d, String id) async {
    final row = _values(
      d,
      d.at ?? clock(),
    ).copyWith(id: Value(id), createdAt: Value(_nowMs));
    final extra = await _money(d, null);
    await db
        .into(db.txns)
        .insert(
          row.copyWith(
            homeMinor: extra.homeMinor,
            toAmount: extra.toAmount,
            origCurrency: extra.origCurrency,
            origMinor: extra.origMinor,
          ),
        );
    await _writeShares(id, d);
    await _writeTags(id, d);
  }

  Future<void> _writeTags(String txnId, TxnDraft d) async {
    final tags = d.tags;
    if (tags == null) return;
    await (db.delete(db.txnTags)..where((t) => t.txnId.equals(txnId))).go();
    for (final tag in tags.toSet()) {
      await db
          .into(db.txnTags)
          .insert(TxnTagsCompanion.insert(txnId: txnId, tagId: tag));
    }
  }

  /// [id] is given only for entries that must never be made twice.
  Future<String> addTxn(TxnDraft d, {String? id}) async {
    _check(d);
    final key = id ?? newId();
    await db.transaction(() => _insert(d, key));
    notifyListeners();
    return key;
  }

  Future<void> updateTxn(String id, TxnDraft d) async {
    _check(d);
    final old = await txn(id);
    final extra = await _money(d, old);
    final row = _values(d, d.at ?? old!.at).copyWith(
      homeMinor: extra.homeMinor,
      toAmount: extra.toAmount,
      origCurrency: extra.origCurrency,
      origMinor: extra.origMinor,
    );
    await db.transaction(() async {
      await (db.update(db.txns)..where((t) => t.id.equals(id))).write(row);
      await _writeShares(id, d);
      await _writeTags(id, d);
    });
    notifyListeners();
  }

  /// Saves many at once, telling listeners only when all are in.
  Future<List<String>> addAll(List<TxnDraft> drafts) async {
    final ids = <String>[];
    await db.transaction(() async {
      for (final d in drafts) {
        _check(d);
        final id = newId();
        await _insert(d, id);
        ids.add(id);
      }
    });
    notifyListeners();
    return ids;
  }

  Future<void> deleteAll(List<String> ids) async {
    await (db.update(db.txns)..where((t) => t.id.isIn(ids))).write(
      TxnsCompanion(deletedAt: Value(_nowMs)),
    );
    notifyListeners();
  }

  /// Everyone, hidden people too, for exports.
  Future<List<PersonRow>> allPeople() => db.select(db.people).get();

  Future<List<SettlementRecord>> allSettlements() async {
    final rows = await db.customSelect('''
      SELECT s.local_day, s.amount, s.account_id, p.name AS person,
        a.name AS account
      FROM settlement s JOIN person p ON p.id = s.person_id
      LEFT JOIN account a ON a.id = s.account_id
      WHERE s.deleted_at IS NULL ORDER BY s.at_ms DESC''').get();
    return [
      for (final r in rows)
        SettlementRecord(
          day: r.read<String>('local_day'),
          amount: Money(r.read<int>('amount')),
          personName: r.read<String>('person'),
          accountName: r.readNullable<String>('account') ?? '',
          accountId: r.readNullable<String>('account_id'),
        ),
    ];
  }

  Future<void> setWorth(String id, bool? worth) async {
    await (db.update(
      db.txns,
    )..where((t) => t.id.equals(id))).write(TxnsCompanion(worth: Value(worth)));
    notifyListeners();
  }

  Future<void> deleteTxn(String id) => _setDeleted(id, _nowMs);
  Future<void> restoreTxn(String id) => _setDeleted(id, null);

  /// Refunds go and come back with their expense, but one deleted on its own
  /// stays deleted.
  Future<void> _setDeleted(String id, int? at) async {
    final row = await (db.select(
      db.txns,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    final was = row.deletedAt;
    await (db.update(db.txns)..where(
          (t) =>
              t.id.equals(id) |
              (t.refundOf.equals(id) &
                  (at != null || was == null
                      ? t.deletedAt.isNull()
                      : t.deletedAt.equals(was))),
        ))
        .write(TxnsCompanion(deletedAt: Value(at)));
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
    if (categoryId != null) {
      // A category holds what is under it too.
      add('(t.category_id = ? OR c.parent_id = ?)', [categoryId, categoryId]);
    }
    if (accountId != null) {
      add('(t.account_id = ? OR t.to_account_id = ?)', [accountId, accountId]);
    }
    final q = query?.trim() ?? '';
    if (q.isNotEmpty) {
      final like = '%${q.replaceAll(',', '')}%';
      add(
        '(t.title LIKE ? OR t.note LIKE ? OR c.name LIKE ? '
        'OR CAST(t.amount / 100 AS TEXT) LIKE ? OR t.place LIKE ? '
        'OR EXISTS (SELECT 1 FROM txn_tag x JOIN tag g ON g.id = x.tag_id '
        'WHERE x.txn_id = t.id AND g.name LIKE ?))',
        [like, like, like, like, like, like],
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
        a.currency AS currency,
        c.name AS category_name, c.icon AS category_icon, p.name AS payer,
        (SELECT COALESCE(SUM(r.amount), 0) FROM txn r
          WHERE r.refund_of = t.id AND r.deleted_at IS NULL) AS refunded
      FROM txn t
      LEFT JOIN account a ON a.id = t.account_id
      LEFT JOIN person p ON p.id = t.paid_by
      LEFT JOIN account b ON b.id = t.to_account_id
      LEFT JOIN category c ON c.id = t.category_id
      WHERE ${['t.deleted_at IS NULL', ...where].join(' AND ')}
      ORDER BY t.local_day DESC, t.at_ms DESC, t.rowid DESC
      ${limit == null ? '' : 'LIMIT $limit'}''',
          variables: [for (final a in args) Variable(a)],
        )
        .get();
    final shares = <String, Map<String, Money>>{};
    final shared = [
      for (final r in rows)
        if (r.readNullable<int>('my_share') != null) r.read<String>('id'),
    ];
    if (shared.isNotEmpty) {
      for (final row in await (db.select(
        db.shares,
      )..where((s) => s.txnId.isIn(shared))).get()) {
        (shares[row.txnId] ??= {})[row.personId] = Money(row.amount);
      }
    }
    final tags = <String, Map<String, String>>{};
    if (rows.isNotEmpty) {
      for (final r
          in await db
              .customSelect(
                'SELECT x.txn_id, g.id, g.name FROM txn_tag x '
                'JOIN tag g ON g.id = x.tag_id ORDER BY g.name',
              )
              .get()) {
        (tags[r.read<String>('txn_id')] ??= {})[r.read<String>('id')] = r
            .read<String>('name');
      }
    }
    return [
      for (final r in rows)
        TxnView(
          id: r.read<String>('id'),
          kind: TxnKind.values.byName(r.read<String>('kind')),
          amount: Money(r.read<int>('amount')),
          fee: Money(r.read<int>('fee')),
          accountId: r.read<String>('account_id'),
          accountName: r.readNullable<String>('account_name') ?? '',
          toAccountId: r.readNullable<String>('to_account_id'),
          toAccountName: r.readNullable<String>('to_name'),
          categoryId: r.readNullable<String>('category_id'),
          categoryName: r.readNullable<String>('category_name'),
          categoryIcon: r.readNullable<String>('category_icon'),
          title: r.read<String>('title'),
          note: r.read<String>('note'),
          at: DateTime.fromMillisecondsSinceEpoch(r.read<int>('at_ms')),
          day: r.read<String>('local_day'),
          share: Money(
            r.readNullable<int>('my_share') ?? r.read<int>('amount'),
          ),
          refunded: Money(r.read<int>('refunded')),
          paidBy: r.readNullable<String>('paid_by'),
          paidByName: r.readNullable<String>('payer'),
          refundOf: r.readNullable<String>('refund_of'),
          billId: r.readNullable<String>('bill_id'),
          worth: r.readNullable<bool>('worth'),
          shares: shares[r.read<String>('id')] ?? const {},
          place: r.read<String>('place'),
          currency: r.readNullable<String>('currency'),
          homeAmount: r.readNullable<int>('home_minor') == null
              ? null
              : Money(r.read<int>('home_minor')),
          toAmount: r.readNullable<int>('to_amount') == null
              ? null
              : Money(r.read<int>('to_amount')),
          orig: r.readNullable<String>('orig_currency') == null
              ? null
              : (
                  r.read<String>('orig_currency'),
                  Money(r.read<int>('orig_minor')),
                ),
          tags: tags[r.read<String>('id')] ?? const {},
        ),
    ];
  }

  /// Your shares of expenses, less their refunds, plus transfer fees.
  Future<Money> spent(String from, String to) async {
    final r = await db
        .customSelect(
          '''
      SELECT COALESCE(SUM(CASE t.kind
        WHEN 'expense' THEN MAX(0, COALESCE(t.my_share, t.amount)
          - (SELECT COALESCE(SUM(r.amount), 0) FROM txn r
             WHERE r.refund_of = t.id AND r.deleted_at IS NULL))
          * COALESCE(t.home_minor, t.amount) / t.amount
        WHEN 'transfer' THEN t.fee * COALESCE(t.home_minor, t.amount) / t.amount
        ELSE 0 END), 0) AS total
      FROM txn t WHERE t.deleted_at IS NULL AND t.local_day BETWEEN ? AND ?''',
          variables: [Variable(from), Variable(to)],
        )
        .getSingle();
    return Money(r.read<int>('total'));
  }

  Future<void> refund(
    String txnId,
    Money amount, {
    required String accountId,
  }) async {
    final of = await txn(txnId);
    if (of == null ||
        of.kind != TxnKind.expense ||
        amount.minor <= 0 ||
        amount.minor > (of.amount - of.refunded).minor) {
      throw ArgumentError.value(amount, 'refund');
    }
    if (await _currencyOf(accountId) != of.currency) {
      throw ArgumentError('a refund stays in its currency');
    }
    await addTxn(
      TxnDraft(
        kind: TxnKind.refund,
        amount: amount,
        accountId: accountId,
        title: trf('Refund: {name}', {'name': of.label}),
        refundOf: txnId,
      ),
    );
  }

  // People

  Future<String> addPerson(String name) async {
    final id = newId();
    await db
        .into(db.people)
        .insert(PeopleCompanion.insert(id: id, name: name, createdAt: _nowMs));
    notifyListeners();
    return id;
  }

  Future<void> renamePerson(String id, String name) async {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    await (db.update(db.people)..where((p) => p.id.equals(id))).write(
      PeopleCompanion(name: Value(name.trim())),
    );
    notifyListeners();
  }

  /// Only someone settled up can be removed, so no money goes missing.
  Future<void> removePerson(String id) async {
    final person = (await people()).firstWhere((p) => p.id == id);
    if (person.balance.minor != 0) throw StateError('not settled');
    await (db.update(db.people)..where((p) => p.id.equals(id))).write(
      PeopleCompanion(deletedAt: Value(_nowMs)),
    );
    notifyListeners();
  }

  Future<List<PersonView>> people({String? asOf}) async {
    final rows = await db
        .customSelect(
          '''
      SELECT p.id, p.name,
        COALESCE((SELECT SUM(s.amount) FROM share s JOIN txn t ON t.id = s.txn_id
          WHERE s.person_id = p.id AND t.deleted_at IS NULL
            AND t.local_day <= ?1), 0)
        - COALESCE((SELECT SUM(t.my_share) FROM txn t
          WHERE t.paid_by = p.id AND t.deleted_at IS NULL
            AND t.local_day <= ?1), 0)
        - COALESCE((SELECT SUM(x.amount) FROM settlement x
          WHERE x.person_id = p.id AND x.deleted_at IS NULL
            AND x.local_day <= ?1), 0) AS balance
      FROM person p WHERE p.deleted_at IS NULL
      ORDER BY p.created_at, p.rowid''',
          variables: [Variable(asOf ?? '9999-12-31')],
        )
        .get();
    return [
      for (final r in rows)
        PersonView(
          id: r.read<String>('id'),
          name: r.read<String>('name'),
          balance: Money(r.read<int>('balance')),
        ),
    ];
  }

  /// Records money between you and a person; positive when they pay you.
  Future<String> settle(
    String personId,
    Money amount, {
    String? accountId,
  }) async {
    if (amount.minor == 0) throw ArgumentError.value(amount, 'amount');
    final id = newId();
    final now = clock();
    await db
        .into(db.settlements)
        .insert(
          SettlementsCompanion.insert(
            id: id,
            personId: personId,
            amount: amount.minor,
            accountId: Value(accountId),
            atMs: now.millisecondsSinceEpoch,
            localDay: dayOf(now),
          ),
        );
    notifyListeners();
    return id;
  }

  Future<void> deleteSettlement(String id) async {
    await (db.update(db.settlements)..where((s) => s.id.equals(id))).write(
      SettlementsCompanion(deletedAt: Value(_nowMs)),
    );
    notifyListeners();
  }

  /// The expenses a person has a part in, newest first.
  Future<List<TxnView>> txnsWith(String personId) => _query(
    [
      '(t.paid_by = ? OR EXISTS (SELECT 1 FROM share s '
          'WHERE s.txn_id = t.id AND s.person_id = ?))',
    ],
    [personId, personId],
    limit: 50,
  );

  Future<List<SettlementView>> settlementsWith(String personId) async {
    final rows =
        await (db.select(db.settlements)
              ..where((s) => s.personId.equals(personId) & s.deletedAt.isNull())
              ..orderBy([(s) => OrderingTerm.desc(s.atMs)])
              ..limit(20))
            .get();
    return [
      for (final r in rows)
        SettlementView(id: r.id, amount: Money(r.amount), day: r.localDay),
    ];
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
