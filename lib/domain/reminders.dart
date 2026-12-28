import '../l10n/tr.dart';

/// A local notification. Its words reveal no names or amounts.
class Reminder {
  const Reminder(this.id, this.at, this.title, this.body);

  final int id;
  final DateTime at;
  final String title, body;
}

/// What to schedule for the next two weeks of check-ins and two months of
/// bills. [checkIn] is minutes after midnight, or null if off.
List<Reminder> reminderPlan({
  required DateTime now,
  required bool loggedToday,
  required List<DateTime> billDays,
  int? checkIn,
  DateTime? backupDue,
}) {
  final out = <Reminder>[];
  if (checkIn != null) {
    for (var i = loggedToday ? 1 : 0; i < 14; i++) {
      final at = DateTime(now.year, now.month, now.day + i, 0, checkIn);
      if (at.isAfter(now)) {
        out.add(
          Reminder(
            100 + i,
            at,
            tr('Anything to note today?'),
            tr('A few seconds in Kasvo keeps the picture true.'),
          ),
        );
      }
    }
  }
  final days = {
    for (final d in billDays) DateTime(d.year, d.month, d.day - 1, 9),
  }.where((at) => at.isAfter(now) && at.difference(now).inDays <= 60);
  for (final (i, at) in (days.toList()..sort()).indexed) {
    out.add(
      Reminder(
        200 + i,
        at,
        tr('A bill is due tomorrow'),
        tr('Open Kasvo to see it.'),
      ),
    );
  }
  if (backupDue != null) {
    var at = DateTime(backupDue.year, backupDue.month, backupDue.day, 10);
    if (!at.isAfter(now)) at = DateTime(now.year, now.month, now.day + 1, 10);
    out.add(
      Reminder(
        300,
        at,
        tr('Time to back up'),
        tr('A recent backup is the only way back if this phone is lost.'),
      ),
    );
  }
  return out;
}
