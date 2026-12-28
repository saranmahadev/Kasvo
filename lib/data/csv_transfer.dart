import '../domain/csv.dart';
import '../domain/day.dart';
import '../domain/money.dart';
import 'ledger.dart';

/// A spreadsheet runs a cell starting with these as a formula.
String _safe(String text) =>
    text.startsWith(RegExp(r'[=+\-@\t\r]')) ? "'$text" : text;

Future<String> exportCsv(Ledger ledger, String currency) async {
  final names = {for (final p in await ledger.allPeople()) p.id: p.name};
  final rows = <List<String>>[
    [
      'date', 'time', 'type', 'amount', 'currency', 'account', 'to_account', //
      'category', 'title', 'note', 'fee', 'your_share', 'person', 'place',
      'tags',
    ],
  ];
  for (final t in await ledger.txns()) {
    rows.add([
      t.day,
      '${t.at.hour.toString().padLeft(2, '0')}:'
          '${t.at.minute.toString().padLeft(2, '0')}',
      t.kind.name,
      t.amount.plain,
      t.currency ?? currency,
      _safe(t.accountName),
      _safe(t.toAccountName ?? ''),
      _safe(t.categoryName ?? ''),
      _safe(t.title),
      _safe(t.note),
      t.fee == Money.zero ? '' : t.fee.plain,
      t.isShared ? t.share.plain : '',
      _safe(
        t.paidByName ?? [for (final id in t.shares.keys) names[id]].join(' + '),
      ),
      _safe(t.place),
      _safe(t.tags.values.join(' ')),
    ]);
  }
  for (final s in await ledger.allSettlements()) {
    rows.add([
      s.day, '', 'settlement', s.amount.plain, currency, //
      _safe(s.accountName), '', '', '', '', '', '', _safe(s.personName), '',
      '',
    ]);
  }
  return writeCsv(rows);
}

enum DateOrder {
  dayFirst('Day first'),
  monthFirst('Month first');

  const DateOrder(this.label);
  final String label;
}

/// `2026-01-31`, `31/01/2026`, `31-Jan-26` and their variants.
DateTime? parseDate(String text, DateOrder order) {
  final parts = text.trim().split(RegExp(r'[-/. ]+'));
  if (parts.length < 3) return null;
  const months = [
    'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
    'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
  ];
  int? month(String s) => s.length >= 3 && int.tryParse(s) == null
      ? months.indexOf(s.substring(0, 3).toLowerCase()) + 1
      : int.tryParse(s);
  int? y, m, d;
  if (parts[0].length == 4) {
    (y, m, d) = (
      int.tryParse(parts[0]),
      month(parts[1]),
      int.tryParse(parts[2]),
    );
  } else {
    final named = int.tryParse(parts[1]) == null;
    final dayFirst = named || order == DateOrder.dayFirst;
    d = int.tryParse(parts[dayFirst ? 0 : 1]);
    m = month(parts[dayFirst ? 1 : 0]);
    y = int.tryParse(parts[2]);
    if (y != null && y < 100) y += 2000;
  }
  if (y == null || m == null || d == null || y < 1970 || y > 2200) return null;
  final date = DateTime(y, m, d, 12);
  // Rejects 31 February rather than rolling into March.
  return date.month == m && date.day == d ? date : null;
}

/// Which column holds what. Either [amount] or [debit]/[credit] is set.
class Mapping {
  const Mapping({
    this.date,
    this.title,
    this.amount,
    this.debit,
    this.credit,
    this.direction,
  });

  /// [direction] is a column saying `Dr` or `Cr` beside one amount.
  final int? date, title, amount, debit, credit, direction;

  bool get isComplete =>
      date != null && (amount != null || debit != null || credit != null);
}

/// The table from its header row on: banks put their own lines above it.
List<List<String>> fromHeader(List<List<String>> table) {
  bool isHeader(List<String> row) {
    final cells = [for (final c in row) c.toLowerCase()];
    return cells.any((c) => c.contains('date')) &&
        cells.any(
          (c) => [
            'amount',
            'debit',
            'credit',
            'withdraw',
            'deposit',
            'money',
          ].any(c.contains),
        );
  }

  final at = table.indexWhere(isHeader);
  return at <= 0 ? table : table.sublist(at);
}

final _direction = RegExp(r'^(dr|cr|debit|credit)\.?$', caseSensitive: false);

Mapping guessMapping(
  List<String> header, [
  Iterable<List<String>> rows = const [],
]) {
  int? direction;
  final sample = rows.take(20).toList();
  for (var i = 0; i < header.length; i++) {
    final cells = [
      for (final r in sample)
        if (i < r.length && r[i].trim().isNotEmpty) r[i].trim(),
    ];
    if (cells.isNotEmpty && cells.every(_direction.hasMatch)) direction = i;
  }
  int? find(List<String> words) {
    for (final w in words) {
      for (var i = 0; i < header.length; i++) {
        if (i != direction && header[i].toLowerCase().contains(w)) return i;
      }
    }
    return null;
  }

  final debit = find(['debit', 'withdrawal', 'money out', 'paid out']);
  final credit = find(['credit', 'deposit', 'money in', 'paid in']);
  return Mapping(
    date: find(['date']),
    title: find(['description', 'narration', 'title', 'payee', 'detail']),
    amount: debit == null && credit == null ? find(['amount']) : null,
    debit: debit,
    credit: credit,
    direction: debit == null && credit == null ? direction : null,
  );
}

class ImportRow {
  const ImportRow({
    required this.day,
    required this.amount,
    required this.title,
    required this.income,
  });

  final DateTime day;
  final Money amount;
  final String title;
  final bool income;
}

class Parsed {
  const Parsed(this.rows, this.unreadable);

  final List<ImportRow> rows;
  final int unreadable;
}

/// A signed amount such as `-5`, `(5.00)`, `₹1,200` or `5 Dr`.
(Money, bool)? _signed(String text) {
  var s = text.trim().toLowerCase();
  if (s.isEmpty) return null;
  final negative = s.startsWith('-') || s.startsWith('(') || s.endsWith('dr');
  s = s.replaceAll(RegExp(r'rs\.?|inr'), '');
  s = s.replaceAll(RegExp(r'[^0-9.,]|^\.'), '');
  final money = Money.tryParse(s);
  return money == null || money.minor == 0 ? null : (money, negative);
}

Parsed readRows(Iterable<List<String>> rows, Mapping map, DateOrder order) {
  final out = <ImportRow>[];
  var unreadable = 0;
  for (final row in rows) {
    String at(int? i) => i == null || i >= row.length ? '' : row[i];
    final day = parseDate(at(map.date), order);
    Money? amount;
    var income = false;
    if (map.amount != null) {
      final v = _signed(at(map.amount));
      if (v != null) (amount, income) = (v.$1, !v.$2);
      final way = at(map.direction).trim().toLowerCase();
      if (way.startsWith('d')) income = false;
      if (way.startsWith('c')) income = true;
    } else {
      final debit = _signed(at(map.debit)), credit = _signed(at(map.credit));
      if (debit != null) {
        amount = debit.$1;
      } else if (credit != null) {
        (amount, income) = (credit.$1, true);
      }
    }
    if (day == null || amount == null) {
      unreadable++;
      continue;
    }
    var title = at(map.title).trim();
    if (title.startsWith("'")) title = title.substring(1);
    out.add(ImportRow(day: day, amount: amount, title: title, income: income));
  }
  return Parsed(out, unreadable);
}

class Imported {
  const Imported(this.ids, this.duplicates, {this.accountId, this.shift = 0});

  /// How far the starting balance was moved, so undo can move it back.
  final String? accountId;
  final int shift;

  final List<String> ids;
  final int duplicates;
}

/// The day the account was added, when its balance was entered.
Future<String> accountSince(Ledger ledger, String accountId) async {
  final row = await (ledger.db.select(
    ledger.db.accounts,
  )..where((a) => a.id.equals(accountId))).getSingle();
  return dayOf(DateTime.fromMillisecondsSinceEpoch(row.createdAt));
}

/// Saves [rows], leaving out ones already recorded in the account. With
/// [beforeBalance], rows older than the account are taken as already counted
/// in its starting balance.
Future<Imported> importRows(
  Ledger ledger,
  List<ImportRow> rows, {
  required String accountId,
  bool beforeBalance = false,
}) async {
  if (rows.isEmpty) return const Imported([], 0);
  final days = [for (final r in rows) dayOf(r.day)]..sort();
  String key(String day, Money amount, bool income) =>
      '$day|${amount.minor}|$income';
  // Counted, so two equal teas in a file and one on record import one.
  final seen = <String, int>{};
  for (final t in await ledger.txns(
    accountId: accountId,
    from: days.first,
    to: days.last,
  )) {
    // Money arriving, as a statement would show it.
    final arrived = t.kind == TxnKind.transfer
        ? t.toAccountId == accountId
        : t.kind != TxnKind.expense;
    final k = key(t.day, t.amount, arrived);
    seen[k] = (seen[k] ?? 0) + 1;
  }
  for (final s in await ledger.allSettlements()) {
    if (s.accountId != accountId) continue;
    final amount = s.amount.isNegative ? -s.amount : s.amount;
    final k = key(s.day, amount, !s.amount.isNegative);
    seen[k] = (seen[k] ?? 0) + 1;
  }
  final categories = <String, String?>{};
  final other = (await ledger.categories())
      .where((c) => c.icon == Ledger.otherIcon)
      .firstOrNull
      ?.id;
  final drafts = <TxnDraft>[];
  var duplicates = 0;
  for (final r in rows) {
    final k = key(dayOf(r.day), r.amount, r.income);
    if ((seen[k] ?? 0) > 0) {
      seen[k] = seen[k]! - 1;
      duplicates++;
      continue;
    }
    drafts.add(
      r.income
          ? TxnDraft.income(r.amount, accountId, title: r.title, at: r.day)
          : TxnDraft.expense(
              r.amount,
              accountId,
              title: r.title,
              at: r.day,
              categoryId: categories[r.title] ??=
                  await ledger.categoryFor(r.title) ?? other,
            ),
    );
  }
  final ids = await ledger.addAll(drafts);
  var shift = 0;
  if (beforeBalance) {
    final since = await accountSince(ledger, accountId);
    for (final d in drafts) {
      if (dayOf(d.at!).compareTo(since) < 0) {
        shift += d.kind == TxnKind.income ? -d.amount.minor : d.amount.minor;
      }
    }
    await ledger.shiftOpening(accountId, shift);
  }
  return Imported(ids, duplicates, accountId: accountId, shift: shift);
}

Future<void> undoImport(Ledger ledger, Imported done) async {
  if (done.accountId != null) {
    await ledger.shiftOpening(done.accountId!, -done.shift);
  }
  await ledger.deleteAll(done.ids);
}
