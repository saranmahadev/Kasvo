/// What a fixed deposit is worth on [on]: compounded each full quarter, simple
/// for the days left over, and no longer after [maturity].
int depositValue(
  int principal,
  int rateBp,
  DateTime start,
  DateTime on, {
  DateTime? maturity,
}) {
  final end = maturity != null && on.isAfter(maturity) ? maturity : on;
  DateTime quarter(int n) {
    final last = DateTime(start.year, start.month + 3 * n + 1, 0).day;
    return DateTime(
      start.year,
      start.month + 3 * n,
      start.day < last ? start.day : last,
    );
  }

  var value = principal, n = 0;
  while (n < 400 && !quarter(n + 1).isAfter(end)) {
    value += (value * rateBp + 20000) ~/ 40000;
    n++;
  }
  final days = DateTime.utc(end.year, end.month, end.day)
      .difference(
        DateTime.utc(quarter(n).year, quarter(n).month, quarter(n).day),
      )
      .inDays;
  if (days > 0) value += value * rateBp * days ~/ 3650000;
  return value;
}
