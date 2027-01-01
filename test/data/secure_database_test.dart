import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/database.dart';
import 'package:kasvo/data/key_store.dart';
import 'package:kasvo/data/secure_database.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('kasvo'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> write(String path, String key) async {
    final db = AppDatabase(openEncryptedDatabase(path, key));
    await db.putSetting('currency', 'INR-marker-value');
    await db.close();
  }

  test('FND-6 the file does not hold plain text', () async {
    final path = '${dir.path}/k.db';
    await write(path, KeyStore.generateKey());
    final bytes = String.fromCharCodes(File(path).readAsBytesSync());
    expect(bytes.startsWith('SQLite format 3'), isFalse);
    expect(bytes.contains('INR-marker-value'), isFalse);
  });

  test('FND-6 the right key reads and a wrong key fails', () async {
    final path = '${dir.path}/k.db';
    final key = KeyStore.generateKey();
    await write(path, key);

    final again = AppDatabase(openEncryptedDatabase(path, key));
    expect(await again.getSetting('currency'), 'INR-marker-value');
    await again.close();

    final wrong = AppDatabase(
      openEncryptedDatabase(path, KeyStore.generateKey()),
    );
    await expectLater(wrong.getSetting('currency'), throwsA(anything));
    await wrong.close();
  });

  test('FND-7 a 256-bit key is made once and reused', () async {
    final store = MemoryKeyStore();
    final first = await store.getOrCreateKey();
    expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(await store.getOrCreateKey(), first);
  });

  test('FND-7 only hex keys reach the database', () {
    expect(
      () => openEncryptedDatabase('${dir.path}/x.db', "x'; DROP TABLE a; --"),
      throwsArgumentError,
    );
  });
}

class MemoryKeyStore extends KeyStore {
  String? _key;

  @override
  Future<String?> read() async => _key;

  @override
  Future<void> write(String key) async => _key = key;
}
