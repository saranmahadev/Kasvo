import '../data/ledger.dart';
import '../domain/money.dart';
import '../platform/device.dart';

/// Everything screens are given.
class Deps {
  Deps({required this.ledger, required this.device});

  final Ledger ledger;
  final Device device;
  String currency = 'INR';

  Future<void> load() async {
    currency = await ledger.setting('currency') ?? 'INR';
  }

  String money(Money amount) => amount.format(currency: currency);
}
