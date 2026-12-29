part of '../ledger.dart';

/// Where the money is.
extension LedgerAccounts on Ledger {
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
    await changed();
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
    await changed();
  }

  /// Moves the starting balance by [minor], whatever kind of account.
  Future<void> shiftOpening(String id, int minor) async {
    if (minor == 0) return;
    await db.customUpdate(
      'UPDATE account SET opening = opening + ? WHERE id = ?',
      variables: [Variable(minor), Variable(id)],
      updates: {db.accounts},
    );
    await changed();
  }

  Future<void> hideAccount(String id) async {
    await (db.update(db.accounts)..where((a) => a.id.equals(id))).write(
      AccountsCompanion(deletedAt: Value(_nowMs)),
    );
    await changed();
  }

  Future<void> unhideAccount(String id) async {
    await (db.update(db.accounts)..where((a) => a.id.equals(id))).write(
      const AccountsCompanion(deletedAt: Value(null)),
    );
    await changed();
  }

  Future<List<AccountRow>> hiddenAccounts() => (db.select(
    db.accounts,
  )..where((a) => a.deletedAt.isNotNull() & a.currency.isNull())).get();

  /// Loans are left out unless asked for: nothing is paid from one. [asOf]
  /// counts only what happened up to that day.
  Future<List<AccountView>> accounts({bool loans = false, String? asOf}) async {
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
      FROM account a WHERE a.deleted_at IS NULL AND a.currency IS NULL
      ORDER BY a.created_at, a.rowid''',
          variables: [Variable(until)],
        )
        .get();
    return [
      for (final r in rows)
        if (loans || r.read<String>('type') != AccountType.loan.name)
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
}
