import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/backup.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/ledger.dart';

import '../support/harness.dart';

void main() {
  test('DATA-1 only what is used is stored', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final tables = {for (final t in db.allTables) t.actualTableName};
    expect(
      tables.intersection({'set_aside', 'asset', 'template', 'rate'}),
      isEmpty,
    );
    final columns = {
      for (final t in db.allTables)
        for (final c in t.$columns) '${t.actualTableName}.${c.$name}',
    };
    expect(
      columns.intersection({
        'account.currency',
        'category.limit_minor',
        'txn.home_minor',
        'txn.to_amount',
        'txn.orig_currency',
        'txn.orig_minor',
      }),
      isEmpty,
    );
    expect(db.schemaVersion, 1);
    await db.close();
  });

  test('DATA-2 an older database does not open', () async {
    late final dynamic file;
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          file = raw;
          raw.execute('CREATE TABLE set_aside (id TEXT)');
          raw.execute('PRAGMA user_version = 11');
        },
      ),
    );
    await expectLater(db.getSetting('currency'), throwsA(anything));
    expect(file.select('SELECT name FROM sqlite_master'), hasLength(1));
  });

  test('DATA-3 an older backup is refused', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final old = utf8.encode(jsonEncode({'kasvo': 1, 'schema': 11}));
    await expectLater(
      restoreBackup(h.ledger, old, 'a passphrase'),
      throwsA(isA<BackupError>()),
    );
    expect(await h.ledger.categories(), isNotEmpty);
    await h.db.close();
  });
}
