import 'package:drift/drift.dart';

import '../domain/money.dart';
import 'database.dart';
import 'ledger.dart';

export 'database.dart' show TagRow, TemplateRow;

extension Organising on Ledger {
  Future<List<TagRow>> tags() =>
      (db.select(db.tags)..orderBy([(t) => OrderingTerm.asc(t.name)])).get();

  /// The tag of this name, made if it is new. Case is ignored.
  Future<String> addTag(String name) async {
    final wanted = name.trim();
    if (wanted.isEmpty) throw ArgumentError.value(name, 'name');
    for (final t in await tags()) {
      if (t.name.toLowerCase() == wanted.toLowerCase()) return t.id;
    }
    final id = newId();
    await db.into(db.tags).insert(TagsCompanion.insert(id: id, name: wanted));
    await changed();
    return id;
  }

  /// Places typed before, most used first.
  Future<List<String>> places({int limit = 8}) async {
    final rows = await db
        .customSelect(
          "SELECT place, COUNT(*) AS n FROM txn WHERE place != '' "
          'AND deleted_at IS NULL GROUP BY place '
          'ORDER BY n DESC, MAX(at_ms) DESC LIMIT ?',
          variables: [Variable(limit)],
        )
        .get();
    return [for (final r in rows) r.read<String>('place')];
  }

  /// Puts a category under [parentId], or at the top if null. One level only.
  Future<void> setParent(String id, String? parentId) async {
    if (parentId != null) {
      final all = await categories();
      final parent = all.firstWhere((c) => c.id == parentId);
      if (id == parentId ||
          parent.parentId != null ||
          all.any((c) => c.parentId == id)) {
        throw ArgumentError('only one level of sub-categories');
      }
    }
    await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
      CategoriesCompanion(parentId: Value(parentId)),
    );
    await changed();
  }

  // Templates

  Future<List<TemplateRow>> templates() => db.select(db.templates).get();

  Future<String> templateFrom(String txnId) async {
    final t = await txn(txnId);
    if (t == null || t.kind != TxnKind.expense || t.accountId.isEmpty) {
      throw ArgumentError('only your own expense can be a template');
    }
    return addTemplate(
      name: t.label,
      amount: t.amount,
      accountId: t.accountId,
      categoryId: t.categoryId,
      place: t.place,
      tagIds: t.tags.keys.toList(),
    );
  }

  Future<String> addTemplate({
    required String name,
    required Money amount,
    required String accountId,
    String? categoryId,
    String place = '',
    List<String> tagIds = const [],
  }) async {
    final id = newId();
    await db
        .into(db.templates)
        .insert(
          TemplatesCompanion.insert(
            id: id,
            name: name,
            amount: amount.minor,
            accountId: accountId,
            categoryId: Value(categoryId),
            place: place,
            tagIds: tagIds.join(','),
          ),
        );
    await changed();
    return id;
  }

  Future<void> removeTemplate(String id) async {
    await (db.delete(db.templates)..where((t) => t.id.equals(id))).go();
    await changed();
  }

  Future<String> useTemplate(String id) async {
    final t = (await templates()).firstWhere((t) => t.id == id);
    final open = [for (final a in await accounts()) a.id];
    return addTxn(
      TxnDraft.expense(
        Money(t.amount),
        open.contains(t.accountId) ? t.accountId : open.first,
        title: t.name,
        categoryId: t.categoryId,
        place: t.place,
        tags: t.tagIds.isEmpty ? const [] : t.tagIds.split(','),
      ),
    );
  }

  // Receipts

  Future<Uint8List?> receipt(String txnId) async => (await (db.select(
    db.receipts,
  )..where((r) => r.txnId.equals(txnId))).getSingleOrNull())?.data;

  Future<void> setReceipt(String txnId, Uint8List? data) async {
    await (db.delete(db.receipts)..where((r) => r.txnId.equals(txnId))).go();
    if (data != null) {
      await db
          .into(db.receipts)
          .insert(ReceiptsCompanion.insert(txnId: txnId, data: data));
    }
    await changed();
  }
}
