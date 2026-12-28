import 'package:drift/drift.dart';

import '../domain/day.dart';
import '../domain/money.dart';
import 'database.dart';
import 'ledger.dart';

/// Currencies a rate can be typed for.
const currencyCodes = [
  'INR', 'USD', 'EUR', 'GBP', 'THB', 'SGD', 'AED', 'JPY', 'AUD', 'CAD', //
  'LKR', 'MYR',
];

class RateView {
  const RateView(this.code, this.micros, this.day);

  final String code, day;

  /// Home money for one unit, in millionths.
  final int micros;

  bool isOld(DateTime now) => now.difference(parseDay(day)).inDays > 30;

  /// `2.5`, `84`, `0.54`.
  String get text {
    final fraction = '${micros % 1000000}'
        .padLeft(6, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty
        ? '${micros ~/ 1000000}'
        : '${micros ~/ 1000000}.$fraction';
  }
}

/// A typed rate such as `0.5432` in millionths; null if it is not one.
int? parseMicros(String text) {
  final m = RegExp(r'^(\d{0,7})(?:\.(\d{0,6}))?$').firstMatch(text.trim());
  if (m == null) return null;
  final micros =
      int.parse(m[1]!.isEmpty ? '0' : m[1]!) * 1000000 +
      int.parse((m[2] ?? '').padRight(6, '0'));
  return micros > 0 ? micros : null;
}

/// [amount] of a currency worth [micros], in home money.
Money convert(Money amount, int micros) => Money(
  ((BigInt.from(amount.minor) * BigInt.from(micros) + BigInt.from(500000)) ~/
          BigInt.from(1000000))
      .toInt(),
);

extension Currencies on Ledger {
  Future<List<RateView>> rates() async => [
    for (final r in await (db.select(
      db.rates,
    )..orderBy([(r) => OrderingTerm.asc(r.code)])).get())
      RateView(r.code, r.micros, r.day),
  ];

  Future<void> setRate(String code, int micros) async {
    if (micros <= 0) throw ArgumentError.value(micros, 'rate');
    await db
        .into(db.rates)
        .insertOnConflictUpdate(
          RatesCompanion.insert(code: code, micros: micros, day: today),
        );
    await changed();
  }
}
