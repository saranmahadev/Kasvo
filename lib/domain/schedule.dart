enum Cycle {
  monthly('Monthly'),
  fortnightly('Every two weeks'),
  weekly('Weekly'),
  irregular('Irregular');

  const Cycle(this.label);
  final String label;
}

enum Frequency {
  weekly('Weekly'),
  monthly('Monthly'),
  yearly('Yearly');

  const Frequency(this.label);
  final String label;
}

/// [day] of a month, or its last day if the month is shorter.
DateTime _clamped(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day < last ? day : last);
}

DateTime _plusDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// The first payday strictly after [today].
DateTime nextPayday(Cycle cycle, DateTime anchor, DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  switch (cycle) {
    case Cycle.irregular:
      return _plusDays(day, 30);
    case Cycle.monthly:
      final here = _clamped(day.year, day.month, anchor.day);
      return here.isAfter(day)
          ? here
          : _clamped(day.year, day.month + 1, anchor.day);
    case Cycle.weekly || Cycle.fortnightly:
      final step = cycle == Cycle.weekly ? 7 : 14;
      final since = DateTime.utc(
        day.year,
        day.month,
        day.day,
      ).difference(DateTime.utc(anchor.year, anchor.month, anchor.day)).inDays;
      // Dart's % is never negative, so a future anchor works too.
      return _plusDays(day, step - since % step);
  }
}

/// The occurrence after [due]; [dom] is the day of month the bill keeps.
DateTime nextDue(Frequency frequency, DateTime due, int dom) =>
    switch (frequency) {
      Frequency.weekly => _plusDays(due, 7),
      Frequency.monthly => _clamped(due.year, due.month + 1, dom),
      Frequency.yearly => _clamped(due.year + 1, due.month, dom),
    };
