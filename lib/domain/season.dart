/// Diwali follows the moon, so its days are listed.
const _diwali = {'2026-11-08', '2027-10-29', '2028-10-17'};

/// The greeting for a festival day, or null.
String? greeting(DateTime day) {
  if (day.month == 1 && day.day == 1) return 'Happy New Year';
  if (day.month == 1 && day.day >= 14 && day.day <= 16) return 'Happy Pongal';
  if (day.month == 4 && day.day == 14) return 'Happy Tamil New Year';
  final key =
      '${day.year}-${'${day.month}'.padLeft(2, '0')}-'
      '${'${day.day}'.padLeft(2, '0')}';
  return _diwali.contains(key) ? 'Happy Diwali' : null;
}
