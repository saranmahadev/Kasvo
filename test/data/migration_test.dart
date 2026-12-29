import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/database.dart';

import '../support/upgrade.dart';

void main() {
  test('TXN-9 a schema 1 database upgrades and keeps its settings', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute(
            'CREATE TABLE setting (key TEXT NOT NULL, value TEXT NOT NULL, '
            'PRIMARY KEY (key))',
          );
          raw.execute("INSERT INTO setting VALUES ('currency', 'EUR')");
          raw.execute('PRAGMA user_version = 1');
        },
      ),
    );
    expect(await db.getSetting('currency'), 'EUR');
    expect(await db.select(db.accounts).get(), isEmpty);
    await db.close();
  });

  test('PERF-3 an upgrade adds the refund index', () async {
    final db = AppDatabase(NativeDatabase.memory(setup: schemaV5));
    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    expect([
      for (final r in rows) r.read<String>('name'),
    ], contains('txn_refund'));
    await db.close();
  });
}
