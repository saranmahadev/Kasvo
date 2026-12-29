import '../domain/streak.dart';
import 'database.dart';
import 'ledger.dart';

extension Habit on Ledger {
  /// The days that count: entries saved on their day or within the two after,
  /// and days marked as without spending.
  Future<Set<String>> countedDays() async {
    final rows = await db
        .customSelect(
          'SELECT local_day AS day FROM txn WHERE deleted_at IS NULL AND '
          'julianday(date(created_at / 1000 + offset_min * 60, '
          "'unixepoch')) - julianday(local_day) BETWEEN 0 AND 2 "
          'UNION SELECT day FROM habit_day',
        )
        .get();
    return {for (final r in rows) r.read<String>('day')};
  }

  Future<Streak> streak() async => streakOf(await countedDays(), clock());

  Future<void> noSpendToday() async {
    await db
        .into(db.habitDays)
        .insertOnConflictUpdate(HabitDaysCompanion.insert(day: today));
    await changed();
  }
}
