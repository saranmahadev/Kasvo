part of '../ledger.dart';

/// Who owes whom.
extension LedgerPeople on Ledger {
  Future<String> addPerson(String name) async {
    final id = newId();
    await db
        .into(db.people)
        .insert(PeopleCompanion.insert(id: id, name: name, createdAt: _nowMs));
    await changed();
    return id;
  }

  Future<void> renamePerson(String id, String name) async {
    if (name.trim().isEmpty) throw ArgumentError.value(name, 'name');
    await (db.update(db.people)..where((p) => p.id.equals(id))).write(
      PeopleCompanion(name: Value(name.trim())),
    );
    await changed();
  }

  /// Only someone settled up can be removed, so no money goes missing.
  Future<void> removePerson(String id) async {
    final person = (await people()).firstWhere((p) => p.id == id);
    if (person.balance.minor != 0) throw StateError('not settled');
    await (db.update(db.people)..where((p) => p.id.equals(id))).write(
      PeopleCompanion(deletedAt: Value(_nowMs)),
    );
    await changed();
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
    await changed();
    return id;
  }

  Future<void> deleteSettlement(String id) async {
    await (db.update(db.settlements)..where((s) => s.id.equals(id))).write(
      SettlementsCompanion(deletedAt: Value(_nowMs)),
    );
    await changed();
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
}
