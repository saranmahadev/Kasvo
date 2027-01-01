import 'dart:math';

/// Levels, by days ever counted. See specs/features/streaks.md.
const streakLevels = [
  (0, 'Seed'),
  (7, 'Sprout'),
  (30, 'Shoot'),
  (60, 'Sapling'),
  (100, 'Young plant'),
  (200, 'Grower'),
  (365, 'Tree'),
  (730, 'Grove'),
  (1000, 'Forest'),
];

class Streak {
  const Streak({
    required this.current,
    required this.best,
    required this.daysEver,
    required this.rests,
    required this.weeks,
    required this.doneToday,
  });

  /// Days counted in the run that is still alive, and in the longest one.
  final int current, best;
  final int daysEver, rests, weeks;
  final bool doneToday;

  /// Index into [streakLevels].
  int get level => streakLevels.lastIndexWhere((l) => l.$1 <= daysEver);

  /// Days ever that the next level needs; null at the top.
  int? get nextAt =>
      level + 1 < streakLevels.length ? streakLevels[level + 1].$1 : null;
}

/// Calendar days since 1970, so a clock change cannot gain or lose one.
int _number(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

/// [days] are `yyyy-mm-dd`. Days after [today] are left alone.
Streak streakOf(Set<String> days, DateTime today) {
  final now = _number(today);
  final counted = [
    for (final d in days)
      if (_number(DateTime.parse(d)) <= now) _number(DateTime.parse(d)),
  ]..sort();

  var run = 0, best = 0, rests = 0, total = 0;
  int? last;
  for (final day in counted) {
    final missed = last == null ? 0 : day - last - 1;
    if (missed > 0) {
      // Rest days are only spent on a gap they can cover.
      if (missed <= rests) {
        rests -= missed;
      } else {
        run = 0;
      }
    }
    run++;
    total++;
    if (total % 7 == 0) rests = min(2, rests + 1);
    best = max(best, run);
    last = day;
  }
  // Today is still open.
  final since = last == null ? 0 : max(0, now - last - 1);
  if (since > rests) {
    run = 0;
  } else {
    rests -= since;
  }

  // Weeks start on Monday; day 0 was a Thursday.
  int week(int day) => (day + 3) ~/ 7;
  final perWeek = <int, int>{};
  for (final day in counted) {
    perWeek.update(week(day), (n) => n + 1, ifAbsent: () => 1);
  }
  bool full(int w) => (perWeek[w] ?? 0) >= 4;
  // This week does not break the run while it can still be filled.
  var at = full(week(now)) ? week(now) : week(now) - 1;
  var weeks = 0;
  while (full(at)) {
    weeks++;
    at--;
  }

  return Streak(
    current: run,
    best: best,
    daysEver: total,
    rests: rests,
    weeks: weeks,
    doneToday: last == now,
  );
}
