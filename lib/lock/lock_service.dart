import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../data/ledger.dart';

/// The app lock. It guards the screens; the database key is separate.
class LockService {
  LockService(this.ledger, {required this.rounds});

  final Ledger ledger;

  /// PBKDF2 iterations.
  final int rounds;

  static const _pinKey = 'lock.pin';

  static int waitAfter(int failures) =>
      failures < 5 ? 0 : 30 << min(failures - 5, 6);

  Future<bool> enabled() async =>
      (await ledger.setting(_pinKey) ?? '').isNotEmpty;

  Future<String> _hash(String pin, List<int> salt) async {
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: rounds,
      bits: 256,
    ).deriveKeyFromPassword(password: pin, nonce: salt);
    return base64Encode(await key.extractBytes());
  }

  Future<void> setPin(String pin) async {
    final r = Random.secure();
    final salt = List.generate(16, (_) => r.nextInt(256));
    await ledger.setSetting(
      _pinKey,
      '${base64Encode(salt)}:${await _hash(pin, salt)}',
    );
    await _reset();
  }

  Future<void> removePin() async {
    await ledger.setSetting(_pinKey, '');
    await _reset();
  }

  Future<void> _reset() async {
    await ledger.setSetting('lock.failures', '0');
    await ledger.setSetting('lock.until', '0');
  }

  Future<int> waitSeconds() async {
    final until = int.parse(await ledger.setting('lock.until') ?? '0');
    final left = until - ledger.clock().millisecondsSinceEpoch;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  Future<bool> check(String pin) async {
    final stored = await ledger.setting(_pinKey) ?? '';
    if (stored.isEmpty || await waitSeconds() > 0) return false;
    final [salt, hash] = stored.split(':');
    if (await _hash(pin, base64Decode(salt)) == hash) {
      await _reset();
      return true;
    }
    final failures =
        int.parse(await ledger.setting('lock.failures') ?? '0') + 1;
    await ledger.setSetting('lock.failures', '$failures');
    await ledger.setSetting(
      'lock.until',
      '${ledger.clock().millisecondsSinceEpoch + waitAfter(failures) * 1000}',
    );
    return false;
  }
}
