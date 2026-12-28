import 'dart:convert';
import 'dart:typed_data';

import '../app/deps.dart';
import 'backup.dart';

/// Personal has the empty id and lives in the first database.
class Book {
  const Book(this.id, this.name);

  final String id, name;
}

extension Library on Deps {
  Future<List<Book>> books() async {
    final list =
        jsonDecode(await main.setting('books') ?? '[]') as List<dynamic>;
    return [
      const Book('', 'Personal'),
      for (final b in list.cast<Map<String, dynamic>>())
        Book(b['id'] as String, b['name'] as String),
    ];
  }

  Future<void> _write(List<Book> all) => main.setSetting(
    'books',
    jsonEncode([
      for (final b in all)
        if (b.id.isNotEmpty) {'id': b.id, 'name': b.name},
    ]),
  );

  Future<String> createBook(
    String name, {
    required String currency,
    bool copyCategories = false,
  }) async {
    final wanted = name.trim();
    if (wanted.isEmpty) throw ArgumentError.value(name, 'name');
    final id = main.newId();
    final book = await ledgerFor(id);
    await book.db.putSetting('currency', currency);
    await book.db.putSetting('setup.done', 'yes');
    if (copyCategories) {
      final db = book.db;
      for (final c in await ledger.categories()) {
        await db.into(db.categories).insertOnConflictUpdate(c);
      }
    }
    await book.seedDefaults();
    await _write([...await books(), Book(id, wanted)]);
    return id;
  }

  Future<void> removeBook(String id) async {
    if (id.isEmpty) return;
    if (id == bookId) await switchBook('');
    await closeBook(id);
    await _write([
      for (final b in await books())
        if (b.id != id) b,
    ]);
  }

  /// Every book, each encrypted, in one file.
  Future<Uint8List> backupAllBooks(String passphrase) async {
    final out = <Map<String, String>>[];
    for (final b in await books()) {
      final data = await makeBackup(
        await ledgerFor(b.id),
        passphrase,
        rounds: pinRounds * 5,
      );
      out.add({'name': b.name, 'data': base64Encode(data)});
    }
    return utf8.encode(jsonEncode({'kasvo': 1, 'books': out}));
  }

  /// Restores one book into the open one, or a whole set of books.
  Future<void> restore(List<int> file, String passphrase) async {
    Object? head;
    try {
      head = jsonDecode(utf8.decode(file));
    } catch (_) {
      throw const BackupError('Not a Kasvo backup');
    }
    if (head is! Map || head['books'] is! List) {
      return restoreBackup(ledger, file, passphrase);
    }
    final list = [
      for (final b in head['books'] as List)
        ((b as Map)['name'] as String, base64Decode(b['data'] as String)),
    ];
    if (list.isEmpty) throw const BackupError('Not a Kasvo backup');
    await switchBook('');
    // Fails on a wrong passphrase before anything is removed.
    await restoreBackup(main, list.first.$2, passphrase);
    for (final b in await books()) {
      await removeBook(b.id);
    }
    for (final (name, data) in list.skip(1)) {
      final id = await createBook(name, currency: 'INR');
      await restoreBackup(await ledgerFor(id), data, passphrase);
    }
  }
}
