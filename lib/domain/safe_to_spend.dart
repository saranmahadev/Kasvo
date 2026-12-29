import 'dart:math';

import 'money.dart';

class SafeToSpend {
  const SafeToSpend({
    required this.free,
    required this.days,
    required this.daily,
    required this.leftToday,
  });

  final Money free, daily, leftToday;
  final int days;
}

/// See specs/04-calculations.md.
SafeToSpend safeToSpend({
  required Money spendable,
  required Money bills,
  required Money cardDue,
  required Money goalsHeld,
  required Money spentToday,
  required DateTime today,
  required DateTime payday,
}) {
  final free = spendable - bills - cardDue - goalsHeld;
  // Calendar days, counted in UTC so a clock change cannot lose one.
  final days = max(
    1,
    DateTime.utc(
      payday.year,
      payday.month,
      payday.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays,
  );
  final pool = max(0, (free + spentToday).minor);
  final daily = Money(pool ~/ days ~/ 100 * 100);
  return SafeToSpend(
    free: free,
    days: days,
    daily: daily,
    leftToday: daily - spentToday,
  );
}
