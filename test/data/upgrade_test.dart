import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/awards.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/profile.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/domain/money.dart';

import '../support/schema_v1.dart';

final _at = DateTime.utc(2026, 1, 10, 9).millisecondsSinceEpoch;

/// What a person on 1.0.5 might have.
final _tables = <String, List<Map<String, Object?>>>{
  'account': [
    {
      'id': 'a',
      'name': 'Bank',
      'type': 'bank',
      'opening': 5000000,
      'spendable': 1,
      'created_at': _at,
    },
  ],
  'category': [
    {'id': 'f', 'name': 'Food', 'icon': 'food', 'counts_safe': 1, 'sort': 0},
  ],
  'txn': [
    {
      'id': 't',
      'kind': 'expense',
      'amount': 25000,
      'account_id': 'a',
      'category_id': 'f',
      'title': 'Lunch',
      'at_ms': _at,
      'offset_min': 0,
      'local_day': '2026-01-10',
      'created_at': _at,
    },
  ],
  'goal': [
    {
      'id': 'g',
      'name': 'Goa',
      'target': 1000000,
      'per_payday': 0,
      'account_id': 'a',
    },
  ],
  'goal_entry': [
    {'id': 'e', 'goal_id': 'g', 'amount': 300000, 'day': '2026-01-10'},
  ],
};

/// A backup file as 1.0.5 wrote it.
Future<List<int>> _oldBackup(String passphrase) async {
  final cipher = AesGcm.with256bits();
  final salt = List.filled(16, 7);
  final key = await Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 1000,
    bits: 256,
  ).deriveKeyFromPassword(password: passphrase, nonce: salt);
  final box = await cipher.encrypt(
    utf8.encode(jsonEncode(_tables)),
    secretKey: key,
  );
  return utf8.encode(
    jsonEncode({
      'kasvo': 2,
      'schema': 1,
      'rounds': 1000,
      'salt': base64Encode(salt),
      'data': base64Encode(box.concatenation()),
    }),
  );
}

String _insert(String table, Map<String, Object?> row) =>
    'INSERT INTO $table (${row.keys.join(',')}) VALUES '
    '(${row.values.map((v) => v is String ? "'$v'" : '$v').join(',')})';

Future<void> _check(Ledger ledger) async {
  expect((await ledger.accounts()).single.balance, const Money(4975000));
  expect((await ledger.txns()).single.title, 'Lunch');
  expect((await ledger.categories()).single.color, 0);
  final goal = (await ledger.goals()).single;
  expect((goal.holding, goal.closed), (const Money(300000), false));
  expect((await ledger.plan()).goalsHeld, const Money(300000));
  expect((await ledger.profile()).name, '');
  final awards = await ledger.refreshAwards();
  expect(awards.map((a) => a.id), containsAll(['first_coin', 'dream_big']));
  expect(awards.every((a) => a.seen), isTrue);
  expect(await ledger.awardSummary(), awards.length);
}

Ledger _ledger(AppDatabase db) =>
    Ledger(db, clock: () => DateTime(2026, 1, 12, 9));

void main() {
  test('UPG-1 a 1.0.5 database opens with everything kept', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) => schemaV1(raw, [
          for (final MapEntry(:key, :value) in _tables.entries)
            for (final row in value) _insert(key, row),
        ]),
      ),
    );
    await _check(_ledger(db));
    await db.close();
  });

  test('UPG-2 a 1.0.5 backup restores', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final ledger = _ledger(db);
    await ledger.seedDefaults();
    await restoreBackup(
      ledger,
      await _oldBackup('long passphrase'),
      'long passphrase',
    );
    await _check(ledger);
    await db.close();
  });
}
