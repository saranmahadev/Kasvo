import 'schedule.dart';

/// The monthly instalment in minor units, to the nearest rupee. [rateBp] is
/// the yearly rate in hundredths of a percent. Worked in whole numbers.
int emiFor(int principal, int rateBp, int months) {
  if (months <= 0) throw ArgumentError.value(months, 'months');
  if (rateBp == 0) return (principal / months / 100).ceil() * 100;
  final a = BigInt.from(120000), b = BigInt.from(rateBp);
  final grown = (a + b).pow(months);
  final top = BigInt.from(principal) * b * grown;
  final bottom = a * (grown - a.pow(months)) * BigInt.from(100);
  return ((top + bottom ~/ BigInt.two) ~/ bottom).toInt() * 100;
}

/// A month's interest on [outstanding].
int monthInterest(int outstanding, int rateBp) =>
    (outstanding * rateBp + 60000) ~/ 120000;

class Instalment {
  const Instalment(this.due, this.principal, this.interest, this.after);

  final DateTime due;
  final int principal, interest, after;
}

/// The instalments still to come, [dom] being the day of month they keep.
List<Instalment> schedule(
  int outstanding,
  int rateBp,
  int emi,
  DateTime next,
  int dom,
) {
  final out = <Instalment>[];
  var left = outstanding, due = next;
  // Bounded at fifty years.
  while (left > 0 && out.length < 600) {
    final interest = monthInterest(left, rateBp);
    var principal = emi - interest;
    if (principal <= 0) break;
    // A last payment a few rupees long is taken with this one.
    if (principal >= left || left - principal < 100) principal = left;
    left -= principal;
    out.add(Instalment(due, principal, interest, left));
    due = nextDue(Frequency.monthly, due, dom);
  }
  return out;
}

/// The latest day of month [day] on or before [today].
DateTime lastOn(DateTime today, int day) {
  DateTime at(int month) {
    final last = DateTime(today.year, month + 1, 0).day;
    return DateTime(today.year, month, day < last ? day : last);
  }

  final here = at(today.month);
  return here.isAfter(today) ? at(today.month - 1) : here;
}

/// The first day of month [day] after [from].
DateTime firstOnAfter(DateTime from, int day) {
  final here = lastOn(DateTime(from.year, from.month + 1, 0), day);
  return here.isAfter(from) ? here : nextDue(Frequency.monthly, here, day);
}
