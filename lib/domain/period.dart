import 'schedule.dart';

enum BudgetPeriod {
  week('Weekly'),
  month('Monthly'),
  custom('Custom dates');

  const BudgetPeriod(this.label);
  final String label;
}

DateTime _date(DateTime t) => DateTime(t.year, t.month, t.day);

/// Days from [a] to [b], both counted, unmoved by clock changes.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(
      b.year,
      b.month,
      b.day,
    ).difference(DateTime.utc(a.year, a.month, a.day)).inDays +
    1;

/// The first and last day of the period holding [day]. With [payday], a month
/// runs from one payday to the day before the next.
(DateTime, DateTime) periodOf(
  BudgetPeriod period,
  DateTime day, {
  DateTime? from,
  DateTime? to,
  DateTime? payday,
}) {
  final d = _date(day);
  switch (period) {
    case BudgetPeriod.week:
      final start = DateTime(d.year, d.month, d.day - (d.weekday - 1));
      return (start, DateTime(start.year, start.month, start.day + 6));
    case BudgetPeriod.month:
      if (payday == null) {
        return (DateTime(d.year, d.month), DateTime(d.year, d.month + 1, 0));
      }
      final next = nextPayday(Cycle.monthly, payday, d);
      final start = nextPayday(
        Cycle.monthly,
        payday,
        DateTime(next.year, next.month - 1, next.day - 4),
      );
      // The payday on or before [d].
      final first = start.isAfter(d)
          ? DateTime(start.year, start.month - 1, payday.day)
          : start;
      return (first, DateTime(next.year, next.month, next.day - 1));
    case BudgetPeriod.custom:
      return (_date(from ?? d), _date(to ?? from ?? d));
  }
}
