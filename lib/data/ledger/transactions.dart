part of '../ledger.dart';

/// What moved, and what it adds up to.
extension LedgerTransactions on Ledger {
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

  Future<void> _insert(TxnDraft d, String id) async {
    final row = _values(
      d,
      d.at ?? clock(),
    ).copyWith(id: Value(id), createdAt: Value(_nowMs));
    await db.into(db.txns).insert(row);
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
    await changed();
    return key;
  }

  Future<void> updateTxn(String id, TxnDraft d) async {
    _check(d);
    final old = await txn(id);
    // An entry once in another currency is in home money from here on.
    final row = _values(d, d.at ?? old!.at).copyWith(
      homeMinor: const Value(null),
      toAmount: const Value(null),
      origCurrency: const Value(null),
      origMinor: const Value(null),
    );
    await db.transaction(() async {
      await (db.update(db.txns)..where((t) => t.id.equals(id))).write(row);
      await _writeShares(id, d);
      await _writeTags(id, d);
    });
    await changed();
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
    await changed();
    return ids;
  }

  Future<void> deleteAll(List<String> ids) async {
    await (db.update(db.txns)..where((t) => t.id.isIn(ids))).write(
      TxnsCompanion(deletedAt: Value(_nowMs)),
    );
    await changed();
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
    await changed();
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
    await changed();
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
    // Entries of the removed foreign accounts read at their home value.
    final rows = await db
        .customSelect(
          '''
      SELECT t.*, a.name AS account_name, b.name AS to_name,
        COALESCE(t.home_minor, t.amount) AS home_amount,
        t.fee * COALESCE(t.home_minor, t.amount) / t.amount AS home_fee,
        c.name AS category_name, c.icon AS category_icon, p.name AS payer,
        (SELECT COALESCE(SUM(COALESCE(r.home_minor, r.amount)), 0) FROM txn r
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
          amount: Money(r.read<int>('home_amount')),
          fee: Money(r.read<int>('home_fee')),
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
            r.readNullable<int>('my_share') ?? r.read<int>('home_amount'),
          ),
          refunded: Money(r.read<int>('refunded')),
          paidBy: r.readNullable<String>('paid_by'),
          paidByName: r.readNullable<String>('payer'),
          refundOf: r.readNullable<String>('refund_of'),
          billId: r.readNullable<String>('bill_id'),
          worth: r.readNullable<bool>('worth'),
          shares: shares[r.read<String>('id')] ?? const {},
          place: r.read<String>('place'),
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
          - (SELECT COALESCE(SUM(COALESCE(r.home_minor, r.amount)), 0) FROM txn r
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
}
