import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';

import 'ledger.dart';

/// The file is not a backup this app can read with that passphrase.
class BackupError implements Exception {
  const BackupError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The app lock belongs to the phone, not to the records.
bool _deviceOnly(String key) => key.startsWith('lock.');

final _cipher = AesGcm.with256bits();

Future<SecretKey> _key(String passphrase, List<int> salt, int rounds) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: rounds,
  bits: 256,
).deriveKeyFromPassword(password: passphrase, nonce: salt);

/// Every table, encrypted under [passphrase].
Future<Uint8List> makeBackup(
  Ledger ledger,
  String passphrase, {
  required int rounds,
}) async {
  final db = ledger.db;
  final tables = <String, List<Map<String, Object?>>>{};
  for (final table in db.allTables) {
    final name = table.actualTableName;
    final rows = await db.customSelect('SELECT * FROM "$name"').get();
    tables[name] = [
      for (final r in rows)
        if (!(name == 'setting' && _deviceOnly(r.data['key'] as String)))
          {
            for (final MapEntry(:key, :value) in r.data.entries)
              key: value is Uint8List ? {'blob': base64Encode(value)} : value,
          },
    ];
  }
  final r = Random.secure();
  final salt = List.generate(16, (_) => r.nextInt(256));
  final box = await _cipher.encrypt(
    utf8.encode(jsonEncode(tables)),
    secretKey: await _key(passphrase, salt, rounds),
  );
  return utf8.encode(
    jsonEncode({
      'kasvo': 1,
      'schema': db.schemaVersion,
      'rounds': rounds,
      'salt': base64Encode(salt),
      'data': base64Encode(box.concatenation()),
    }),
  );
}

/// Replaces all records with the backup's. Changes nothing if it fails.
Future<void> restoreBackup(
  Ledger ledger,
  List<int> file,
  String passphrase,
) async {
  final db = ledger.db;
  final Map<String, dynamic> tables;
  var schema = 0;
  try {
    var head = jsonDecode(utf8.decode(file)) as Map<String, dynamic>;
    // Earlier versions saved several books in one file; the first is Personal.
    if (head['books'] case final List<dynamic> books) {
      final first = base64Decode((books.first as Map)['data'] as String);
      head = jsonDecode(utf8.decode(first)) as Map<String, dynamic>;
    }
    if (head['kasvo'] != 1) throw const BackupError('Not a Kasvo backup');
    schema = head['schema'] as int;
    if (schema > db.schemaVersion) {
      throw const BackupError(
        'This backup is from a newer Kasvo. Update first.',
      );
    }
    final rounds = head['rounds'] as int;
    // A crafted file must not keep the phone busy for hours.
    if (rounds < 1 || rounds > 2000000) {
      throw const BackupError('Not a Kasvo backup');
    }
    final box = SecretBox.fromConcatenation(
      base64Decode(head['data'] as String),
      nonceLength: _cipher.nonceLength,
      macLength: _cipher.macAlgorithm.macLength,
    );
    final clear = await _cipher.decrypt(
      box,
      secretKey: await _key(
        passphrase,
        base64Decode(head['salt'] as String),
        rounds,
      ),
    );
    tables = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
  } on BackupError {
    rethrow;
  } on SecretBoxAuthenticationError {
    throw const BackupError('Wrong passphrase, or the file is damaged');
  } catch (_) {
    throw const BackupError('Not a Kasvo backup');
  }

  await db.transaction(() async {
    for (final table in db.allTables) {
      final name = table.actualTableName;
      // Only names this schema knows ever reach the SQL.
      final columns = {for (final c in table.$columns) c.$name};
      await db.customStatement(
        name == 'setting'
            ? "DELETE FROM setting WHERE key NOT LIKE 'lock.%' "
            : 'DELETE FROM "$name"',
      );
      for (final row in (tables[name] as List? ?? const [])) {
        final map = row as Map<String, dynamic>;
        if (name == 'setting' && _deviceOnly(map['key'] as String)) continue;
        final keys = [
          for (final k in map.keys)
            if (columns.contains(k)) k,
        ];
        await db.customInsert(
          'INSERT INTO "$name" (${keys.map((k) => '"$k"').join(',')}) '
          'VALUES (${List.filled(keys.length, '?').join(',')})',
          variables: [
            for (final k in keys)
              Variable(
                map[k] is Map
                    ? base64Decode((map[k] as Map)['blob'] as String)
                    : map[k],
              ),
          ],
        );
      }
    }
    if (schema < 6) await db.limitsToBudgets();
  });
  await ledger.changed();
  await ledger.convertSetAsides();
}
