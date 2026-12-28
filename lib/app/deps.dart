import '../data/ledger.dart';
import '../domain/money.dart';

/// Everything screens are given.
class Deps {
  Deps({required this.ledger});

  final Ledger ledger;
  String currency = 'INR';

  Future<void> load() async {
    currency = await ledger.setting('currency') ?? 'INR';
  }

  String money(Money amount) => amount.format(currency: currency);
}
