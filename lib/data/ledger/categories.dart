part of '../ledger.dart';

/// What money went on.
extension LedgerCategories on Ledger {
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
    await changed();
  }

  Future<String> addCategory(String name, {required String icon}) async {
    final id = newId();
    final count = (await db.select(db.categories).get()).length;
    // The colour fewest categories wear, the first of those.
    final live = await categories();
    int uses(int colour) => live.where((c) => c.color == colour).length;
    var colour = 0;
    for (var i = 1; i < 12; i++) {
      if (uses(i) < uses(colour)) colour = i;
    }
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: id,
            name: name,
            icon: icon,
            sort: count,
            color: Value(colour),
          ),
        );
    await changed();
    return id;
  }

  Future<void> updateCategory(
    String id, {
    required String name,
    required String icon,
    Money? limit,
    bool? countsSafe,
    int? color,
  }) async {
    await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(
        name: Value(name),
        icon: Value(icon),
        countsSafe: Value.absentIfNull(countsSafe),
        color: Value.absentIfNull(color),
      ),
    );
    if (limit != null) await _setMonthlyBudget(id, limit);
    await changed();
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
      await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
        CategoriesCompanion(deletedAt: Value(_nowMs)),
      );
      await (db.update(db.categories)..where((c) => c.parentId.equals(id)))
          .write(const CategoriesCompanion(parentId: Value(null)));
    });
    await changed();
  }
}
