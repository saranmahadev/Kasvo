import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'database.dart';
import 'models.dart';

export 'database.dart' show CategoryRow, PersonRow;
export 'models.dart';

part 'ledger/accounts.dart';
part 'ledger/categories.dart';
part 'ledger/people.dart';
part 'ledger/suggestions.dart';
part 'ledger/transactions.dart';

/// The one way in to the records. Listeners reload after every change.
///
/// What it does is split by subject into extensions under `ledger/`, and by
/// feature into the other files of `data/`.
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

  // The categories every new database starts with.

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
}
