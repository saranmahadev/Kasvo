import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/database.dart';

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
}
