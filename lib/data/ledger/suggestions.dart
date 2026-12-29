part of '../ledger.dart';

/// What quick entry offers.
extension LedgerSuggestions on Ledger {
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
