import 'dart:ui' show PlatformDispatcher;

import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../data/books.dart';
import '../data/database.dart';
import '../data/ledger.dart';
import '../domain/money.dart';
import '../l10n/tamil.dart';
import '../l10n/tr.dart';
import '../lock/lock_service.dart';
import '../platform/device.dart';

/// Everything screens are given.
class Deps {
  Deps({
    required Ledger ledger,
    required this.device,
    this.pinRounds = 120000,
    this.openBook,
    this.deleteBook,
  }) : main = ledger,
       _ledger = ledger,
       lock = LockService(ledger, rounds: pinRounds) {
    cues.attach(device, ledger.clock);
  }

  /// The Personal book, which also holds the lock and appearance.
  final Ledger main;

  /// Opens or removes the database of another book.
  final Future<AppDatabase> Function(String id)? openBook;
  final Future<void> Function(String id)? deleteBook;

  Ledger _ledger;
  final _open = <String, Ledger>{};

  /// The book on screen.
  Ledger get ledger => _ledger;
  final book = ValueNotifier('');
  String get bookId => book.value;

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

  Future<Ledger> ledgerFor(String id) async {
    if (id.isEmpty) return main;
    return _open[id] ??= Ledger(
      await openBook!(id),
      clock: main.clock,
      newId: main.newId,
    );
  }

  Future<void> closeBook(String id) async {
    await _open.remove(id)?.db.close();
    await deleteBook?.call(id);
  }

  Future<void> switchBook(String id) async {
    _ledger = await ledgerFor(id);
    currency = await _ledger.setting('currency') ?? 'INR';
    book.value = id;
  }

  Future<void> load() async {
    currency = await ledger.setting('currency') ?? 'INR';
    _speak(
      await main.setting('language') ??
          (PlatformDispatcher.instance.locale.languageCode == 'ta'
              ? 'ta'
              : 'en'),
    );
    themeMode.value =
        ThemeMode.values.asNameMap()[await main.setting('theme')] ??
        ThemeMode.system;
    hideAmounts = await main.setting('hide.amounts') == 'yes';
    cues.sound = await main.setting('cue.sound') != 'off';
    cues.haptic = await main.setting('cue.haptic') != 'off';
    secureScreen = await main.setting('secure.screen') == 'yes';
    lockOn = await lock.enabled();
    lockAfter = int.parse(await main.setting('lock.after') ?? '60');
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
    await main.setSetting('language', code);
    for (final b in await books()) {
      final book = await ledgerFor(b.id);
      for (final c in await book.categories()) {
        final renamed = names[c.name];
        if (renamed != null && renamed != c.name) {
          await book.updateCategory(c.id, name: renamed, icon: c.icon);
        }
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
    await main.setSetting('theme', mode.name);
  }

  Future<void> setLockAfter(String seconds) async {
    lockAfter = int.parse(seconds);
    await main.setSetting('lock.after', seconds);
  }

  Future<void> setSounds(bool on) async {
    cues.sound = on;
    await main.setSetting('cue.sound', on ? 'on' : 'off');
    await ledger.changed();
  }

  Future<void> setHaptics(bool on) async {
    cues.haptic = on;
    await main.setSetting('cue.haptic', on ? 'on' : 'off');
    await ledger.changed();
  }

  Future<void> setHideAmounts(bool on) async {
    hideAmounts = on;
    await main.setSetting('hide.amounts', on ? 'yes' : 'no');
  }

  Future<void> setSecureScreen(bool on) async {
    secureScreen = on;
    await device.setSecure(on);
    await main.setSetting('secure.screen', on ? 'yes' : 'no');
  }

  /// [amount] in [code], or in the book's currency.
  String money(Money amount, [String? code]) => hideAmounts
      ? Money.zero.format(currency: code ?? currency).replaceFirst('0', '••••')
      : amount.format(currency: code ?? currency);

  /// Deletes every record of every book and starts setup again.
  Future<void> erase() async {
    await switchBook('');
    for (final b in await books()) {
      await removeBook(b.id);
    }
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
