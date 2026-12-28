import 'package:drift/drift.dart';

import '../domain/day.dart';
import '../domain/loan.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';
import '../l10n/tr.dart';
import 'database.dart';
import 'ledger.dart';

class PlanView {
  const PlanView({
    required this.id,
    required this.name,
    required this.total,
    required this.months,
    required this.monthly,
    required this.billed,
    required this.unbilled,
  });

  final String id, name;
  final Money total, monthly, unbilled;
  final int months, billed;
}

class CardStatus {
  const CardStatus({
    required this.used,
    required this.due,
    required this.spentSince,
    required this.plans,
    this.limit,
    this.statementDay,
    this.dueDay,
  });

  /// Everything owed, billed or not.
  final Money used, due, spentSince;
  final Money? limit;
  final DateTime? statementDay, dueDay;
  final List<PlanView> plans;

  Money? get available => limit == null ? null : limit! - used;
  Money get unbilled => plans.fold(Money.zero, (s, p) => s + p.unbilled);
}

/// The statement days of a plan so far, oldest first.
List<DateTime> _billings(DateTime first, int months, DateTime today) {
  final out = <DateTime>[];
  var day = first;
  while (out.length < months && !day.isAfter(today)) {
    out.add(day);
    day = nextDue(Frequency.monthly, day, first.day);
  }
  return out;
}

/// What is billed each month: principal and interest.
int _monthly(InstalmentRow r) => emiFor(r.total, r.rateBp, r.months);

/// Principal not yet billed after [billed] statements.
int _unbilled(InstalmentRow r, int billed) {
  if (billed >= r.months) return 0;
  if (r.rateBp == 0) return r.total - r.total * billed ~/ r.months;
  var left = r.total;
  final each = _monthly(r);
  for (var i = 0; i < billed; i++) {
    left -= each - monthInterest(left, r.rateBp);
  }
  return left;
}

extension Cards on Ledger {
  Future<void> setCardTerms(
    String accountId, {
    Money? limit,
    int? statementDay,
    int? dueDay,
  }) async {
    await (db.update(db.accounts)..where((a) => a.id.equals(accountId))).write(
      AccountsCompanion(
        creditLimit: Value(limit?.minor),
        statementDay: Value(statementDay),
        dueDay: Value(dueDay),
      ),
    );
    await changed();
  }

  Future<List<InstalmentRow>> _plans(String accountId) => (db.select(
    db.instalments,
  )..where((p) => p.accountId.equals(accountId) & p.deletedAt.isNull())).get();

  Future<CardStatus> cardStatus(String accountId) async {
    final row = await (db.select(
      db.accounts,
    )..where((a) => a.id.equals(accountId))).getSingle();
    final now = clock();
    final day = DateTime(now.year, now.month, now.day);
    Future<int> owed({String? asOf}) async {
      final a = (await accounts(asOf: asOf))
          .firstWhere((a) => a.id == accountId);
      return a.balance.isNegative ? -a.balance.minor : 0;
    }

    final used = await owed();
    final statement = row.statementDay == null
        ? null
        : lastOn(day, row.statementDay!);
    final views = <PlanView>[];
    var unbilledThen = 0;
    for (final p in await _plans(accountId)) {
      final first = parseDay(p.firstDay);
      final billed = _billings(first, p.months, day).length;
      if (statement != null) {
        unbilledThen += _unbilled(
          p,
          _billings(first, p.months, statement).length,
        );
      }
      if (billed >= p.months) continue;
      views.add(
        PlanView(
          id: p.id,
          name: p.name,
          total: Money(p.total),
          months: p.months,
          monthly: Money(_monthly(p)),
          billed: billed,
          unbilled: Money(_unbilled(p, billed)),
        ),
      );
    }

    var due = used, spentSince = 0;
    if (statement != null) {
      final since = dayOf(statement);
      var paid = 0;
      for (final t in await txns(accountId: accountId)) {
        if (t.day.compareTo(since) <= 0) continue;
        if (t.kind == TxnKind.expense) spentSince += t.amount.minor;
        if (t.toAccountId == accountId ||
            t.kind == TxnKind.refund ||
            t.kind == TxnKind.income) {
          paid += t.amount.minor;
        }
      }
      due = await owed(asOf: since) - unbilledThen - paid;
    } else {
      due = used - views.fold(0, (s, p) => s + p.unbilled.minor);
    }
    return CardStatus(
      used: Money(used),
      due: Money(due < 0 ? 0 : due),
      spentSince: Money(spentSince),
      limit: row.creditLimit == null ? null : Money(row.creditLimit!),
      statementDay: statement,
      dueDay: statement == null || row.dueDay == null
          ? null
          : firstOnAfter(statement, row.dueDay!),
      plans: views,
    );
  }

  Future<void> payCard(String cardId, String fromId, Money amount) =>
      addTxn(TxnDraft.transfer(amount, fromId, cardId));

  /// Spreads a purchase already on the card over [months] statements.
  Future<String> addInstalment(
    String accountId, {
    required String txnId,
    required String name,
    required Money total,
    required int months,
    required int rateBp,
    required DateTime firstStatement,
    Money fee = Money.zero,
  }) async {
    if (months < 2 || months > 120 || total.minor <= 0 || rateBp < 0) {
      throw ArgumentError('bad instalment plan');
    }
    final id = newId();
    await db
        .into(db.instalments)
        .insert(
          InstalmentsCompanion.insert(
            id: id,
            accountId: accountId,
            txnId: txnId,
            name: name,
            total: total.minor,
            months: months,
            rateBp: rateBp,
            firstDay: dayOf(firstStatement),
          ),
        );
    if (fee.minor > 0) {
      await addTxn(
        TxnDraft.expense(
          fee,
          accountId,
          title: trf('Instalment fee: {name}', {'name': name}),
        ),
      );
    }
    await changed();
    return id;
  }

  Future<void> removeInstalment(String id) async {
    await (db.update(db.instalments)..where((p) => p.id.equals(id))).write(
      InstalmentsCompanion(deletedAt: Value(clock().millisecondsSinceEpoch)),
    );
    await changed();
  }

  /// Adds the interest of every statement reached, each only once.
  Future<void> postInterest() async {
    final now = clock();
    var added = false;
    for (final p
        in await (db.select(db.instalments)..where(
              (p) => p.deletedAt.isNull() & p.rateBp.isBiggerThanValue(0),
            ))
            .get()) {
      final days = _billings(parseDay(p.firstDay), p.months, now);
      var left = p.total;
      for (final (i, day) in days.indexed) {
        final interest = monthInterest(left, p.rateBp);
        left -= _monthly(p) - interest;
        final id = 'int-${p.id}-$i';
        final there = await (db.select(
          db.txns,
        )..where((t) => t.id.equals(id))).getSingleOrNull();
        if (there != null || interest <= 0) continue;
        await addTxn(
          TxnDraft.expense(
            Money(interest),
            p.accountId,
            title: trf('Interest: {name}', {'name': p.name}),
            at: DateTime(day.year, day.month, day.day, 12),
          ),
          id: id,
        );
        added = true;
      }
    }
    if (added) await changed();
  }
}
