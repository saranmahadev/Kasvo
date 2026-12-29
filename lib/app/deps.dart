import 'dart:ui' show PlatformDispatcher;

import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../data/ledger.dart';
import '../domain/money.dart';
import '../l10n/tamil.dart';
import '../l10n/tr.dart';
import '../lock/lock_service.dart';
import '../platform/device.dart';

/// Everything screens are given.
class Deps {
  Deps({
    required this.ledger,
    required this.device,
    this.pinRounds = 120000,
    this.deleteLeftovers,
  }) : lock = LockService(ledger, rounds: pinRounds) {
    cues.attach(device, ledger.clock);
  }

  final Ledger ledger;

  /// Removes the files of books that earlier versions could make.
  final Future<void> Function()? deleteLeftovers;

  final Device device;
  final LockService lock;
  final int pinRounds;

  String currency = 'INR';

  /// `en` or `ta`.
  final languageCode = ValueNotifier('en');
  final themeMode = ValueNotifier(ThemeMode.system);
  bool hideAmounts = false;
  bool secureScreen = false;
  bool lockOn = false;

  /// Seconds away before the app locks again.
  int lockAfter = 60;

  Future<void> load() async {
    currency = await ledger.setting('currency') ?? 'INR';
    _speak(
      await ledger.setting('language') ??
          (PlatformDispatcher.instance.locale.languageCode == 'ta'
              ? 'ta'
              : 'en'),
    );
    themeMode.value =
        ThemeMode.values.asNameMap()[await ledger.setting('theme')] ??
        ThemeMode.system;
    hideAmounts = await ledger.setting('hide.amounts') == 'yes';
    cues.sound = await ledger.setting('cue.sound') != 'off';
    cues.haptic = await ledger.setting('cue.haptic') != 'off';
    secureScreen = await ledger.setting('secure.screen') == 'yes';
    lockOn = await lock.enabled();
    lockAfter = int.parse(await ledger.setting('lock.after') ?? '60');
  }

  void _speak(String code) {
    language = code;
    translations = tamil;
    languageCode.value = code;
  }

  /// Also renames the categories Kasvo made and nobody changed.
  Future<void> setLanguage(String code) async {
    final names = {
      for (final name in Ledger.defaultNames)
        (language == 'ta' ? tamil[name] ?? name : name): code == 'ta'
            ? tamil[name] ?? name
            : name,
    };
    _speak(code);
    await ledger.setSetting('language', code);
    for (final c in await ledger.categories()) {
      final renamed = names[c.name];
      if (renamed != null && renamed != c.name) {
        await ledger.updateCategory(c.id, name: renamed, icon: c.icon);
      }
    }
    await ledger.changed();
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

  Future<void> setSounds(bool on) async {
    cues.sound = on;
    await ledger.setSetting('cue.sound', on ? 'on' : 'off');
    await ledger.changed();
  }

  Future<void> setHaptics(bool on) async {
    cues.haptic = on;
    await ledger.setSetting('cue.haptic', on ? 'on' : 'off');
    await ledger.changed();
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
    await deleteLeftovers?.call();
    // How the app looks and sounds is not a record of money.
    final kept = {
      for (final key in ['language', 'theme', 'cue.sound', 'cue.haptic'])
        key: await ledger.setting(key),
    };
    await ledger.eraseAll();
    for (final MapEntry(:key, :value) in kept.entries) {
      if (value != null) await ledger.setSetting(key, value);
    }
    await ledger.setSetting('setup.step', 'start');
    await load();
    await device.setSecure(false);
    await ledger.changed();
  }
}
