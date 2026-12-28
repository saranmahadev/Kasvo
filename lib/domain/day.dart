/// Calendar days as `yyyy-mm-dd` text: sortable and free of time zones.
String dayOf(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${_pad(t.month)}-${_pad(t.day)}';

String _pad(int n) => n.toString().padLeft(2, '0');

DateTime parseDay(String day) => DateTime(
  int.parse(day.substring(0, 4)),
  int.parse(day.substring(5, 7)),
  int.parse(day.substring(8, 10)),
);

/// The first and last day of the month holding [t].
(String, String) monthRange(DateTime t) =>
    (dayOf(DateTime(t.year, t.month)), dayOf(DateTime(t.year, t.month + 1, 0)));

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String monthLabel(DateTime t) => '${monthNames[t.month - 1]} ${t.year}';

/// `12 Jan`.
String shortDay(String day) {
  final d = parseDay(day);
  return '${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
}

/// `Today`, `Yesterday` or `Sat, 10 January`.
String dayLabel(String day, DateTime now) {
  if (day == dayOf(now)) return 'Today';
  if (day == dayOf(DateTime(now.year, now.month, now.day - 1))) {
    return 'Yesterday';
  }
  final d = parseDay(day);
  return '${_weekdays[d.weekday - 1]}, ${d.day} ${monthNames[d.month - 1]}';
}
