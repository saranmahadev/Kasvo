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

  Future<void> seedDefaults() async {
    if ((await db.select(db.categories).get()).isNotEmpty) return;
    for (final (i, (name, icon)) in _defaults.indexed) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              color: Value(i % 12),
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
