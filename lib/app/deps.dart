import 'package:material_ui/material_ui.dart';

import '../data/ledger.dart';
import '../domain/money.dart';
import '../lock/lock_service.dart';
import '../platform/device.dart';

/// Everything screens are given.
class Deps {
  Deps({required this.ledger, required this.device, this.pinRounds = 120000})
    : lock = LockService(ledger, rounds: pinRounds);

  final Ledger ledger;
  final Device device;
  final LockService lock;
  final int pinRounds;

  String currency = 'INR';
  final themeMode = ValueNotifier(ThemeMode.system);
  bool hideAmounts = false;
  bool secureScreen = false;
  bool lockOn = false;

  /// Seconds away before the app locks again.
  int lockAfter = 60;

  Future<void> load() async {
    currency = await ledger.setting('currency') ?? 'INR';
    themeMode.value =
        ThemeMode.values.asNameMap()[await ledger.setting('theme')] ??
        ThemeMode.system;
    hideAmounts = await ledger.setting('hide.amounts') == 'yes';
    secureScreen = await ledger.setting('secure.screen') == 'yes';
    lockOn = await lock.enabled();
    lockAfter = int.parse(await ledger.setting('lock.after') ?? '60');
  }

  Future<void> setCurrency(String code) async {
    currency = code;
    await ledger.setSetting('currency', code);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    await ledger.setSetting('theme', mode.name);
  }

  Future<void> setLockAfter(String seconds) async {
    lockAfter = int.parse(seconds);
    await ledger.setSetting('lock.after', seconds);
  }

  Future<void> setHideAmounts(bool on) async {
    hideAmounts = on;
    await ledger.setSetting('hide.amounts', on ? 'yes' : 'no');
  }

  Future<void> setSecureScreen(bool on) async {
    secureScreen = on;
    await device.setSecure(on);
    await ledger.setSetting('secure.screen', on ? 'yes' : 'no');
  }

  String money(Money amount) => hideAmounts
      ? Money.zero.format(currency: currency).replaceFirst('0', '••••')
      : amount.format(currency: currency);

  /// Deletes every record and starts setup again.
  Future<void> erase() async {
    await ledger.eraseAll();
    await ledger.setSetting('setup.step', 'start');
    await load();
    await device.setSecure(false);
    await ledger.changed();
  }
}
