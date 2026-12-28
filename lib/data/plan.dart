import 'package:drift/drift.dart';

import '../domain/day.dart';
import '../domain/money.dart';
import '../domain/safe_to_spend.dart';
import '../domain/schedule.dart';
import 'cards.dart';
import 'database.dart';
import 'ledger.dart';
import 'loans.dart';
import 'wealth.dart';

class BillView {
  const BillView({
    required this.id,
    required this.name,
    required this.amount,
    required this.frequency,
    required this.due,
    required this.dayOfMonth,
    this.accountId,
    this.categoryId,
    this.kind = TxnKind.expense,
    this.toAccountId,
  });

  final TxnKind kind;
  final String? toAccountId;
  final String id, name, due;
  final Money amount;
  final Frequency frequency;
  final int dayOfMonth;
  final String? accountId, categoryId;
}

class Payment {
  const Payment(this.txnId, this.billId, this.previousDue, this.previousAmount);

  final String txnId, billId, previousDue;
  final Money previousAmount;
}

/// The daily amount and every line behind it.
class Plan {
  const Plan({
    required this.spendable,
    required this.bills,
    required this.cardDue,
    required this.youOwe,
    required this.setAside,
    required this.spentToday,
    required this.payday,
    required this.result,
  });

  final Money spendable, bills, cardDue, youOwe, setAside, spentToday;
  final DateTime payday;
  final SafeToSpend result;
}

extension Planning on Ledger {
  Future<(Cycle, DateTime)> payday() async {
    final cycle = await setting('payday.cycle');
    final anchor = await setting('payday.anchor');
    final now = clock();
    return (
      Cycle.values.asNameMap()[cycle] ?? Cycle.monthly,
      anchor == null ? DateTime(now.year, now.month) : parseDay(anchor),
    );
  }

  Future<void> setPayday(Cycle cycle, DateTime anchor) async {
    await db.putSetting('payday.cycle', cycle.name);
    await db.putSetting('payday.anchor', dayOf(anchor));
    await changed();
  }

  Future<String> addBill({
    required String name,
    required Money amount,
    required Frequency frequency,
    required DateTime due,
    String? accountId,
    String? categoryId,
    TxnKind kind = TxnKind.expense,
    String? toAccountId,
  }) async {
    if (amount.minor <= 0) throw ArgumentError.value(amount, 'amount');
    final id = newId();
    await db
        .into(db.bills)
        .insert(
          BillsCompanion.insert(
            id: id,
            name: name,
            amount: amount.minor,
            frequency: frequency.name,
            nextDue: dayOf(due),
            dayOfMonth: due.day,
            accountId: Value(accountId),
            categoryId: Value(categoryId),
            kind: Value(kind.name),
            toAccountId: Value(toAccountId),
          ),
        );
    await changed();
    return id;
  }

  Future<void> _writeBill(String id, BillsCompanion values) async {
    await (db.update(db.bills)..where((b) => b.id.equals(id))).write(values);
    await changed();
  }

  Future<void> updateBill(
    String id, {
    required String name,
    required Money amount,
    required Frequency frequency,
    required DateTime due,
    String? accountId,
    String? categoryId,
    TxnKind kind = TxnKind.expense,
    String? toAccountId,
  }) async {
    final old = (await bills()).firstWhere((b) => b.id == id);
    await _writeBill(
      id,
      BillsCompanion(
        name: Value(name),
        amount: Value(amount.minor),
        frequency: Value(frequency.name),
        nextDue: Value(dayOf(due)),
        // An unchanged date keeps its day: 31 does not drift to 28.
        dayOfMonth: Value(old.due == dayOf(due) ? old.dayOfMonth : due.day),
        accountId: Value(accountId),
        categoryId: Value(categoryId),
        kind: Value(kind.name),
        toAccountId: Value(toAccountId),
      ),
    );
  }

  Future<void> removeBill(String id) => _writeBill(
    id,
    BillsCompanion(deletedAt: Value(clock().millisecondsSinceEpoch)),
  );

  Future<List<BillView>> bills() async {
    final rows =
        await (db.select(db.bills)
              ..where((b) => b.deletedAt.isNull())
              ..orderBy([(b) => OrderingTerm.asc(b.nextDue)]))
            .get();
    return [
      for (final r in rows)
        BillView(
          id: r.id,
          name: r.name,
          amount: Money(r.amount),
          frequency: Frequency.values.byName(r.frequency),
          due: r.nextDue,
          dayOfMonth: r.dayOfMonth,
          accountId: r.accountId,
          categoryId: r.categoryId,
          kind: TxnKind.values.byName(r.kind),
          toAccountId: r.toAccountId,
        ),
    ];
  }

  /// Records the expense and moves the due date on. [remember] keeps a new
  /// [amount] for next time.
  Future<Payment> payBill(
    String id, {
    required String accountId,
    Money? amount,
    bool remember = false,
  }) async {
    final bill = (await bills()).firstWhere((b) => b.id == id);
    final paid = amount ?? bill.amount;
    final txnId = await addTxn(switch (bill.kind) {
      TxnKind.income => TxnDraft.income(
        paid,
        accountId,
        title: bill.name,
        billId: id,
      ),
      TxnKind.transfer => TxnDraft.transfer(
        paid,
        accountId,
        bill.toAccountId,
        title: bill.name,
        billId: id,
      ),
      _ => TxnDraft.expense(
        paid,
        accountId,
        title: bill.name,
        categoryId: bill.categoryId,
        billId: id,
      ),
    });
    await _writeBill(
      id,
      BillsCompanion(
        nextDue: Value(
          dayOf(nextDue(bill.frequency, parseDay(bill.due), bill.dayOfMonth)),
        ),
        amount: remember ? Value(paid.minor) : const Value.absent(),
      ),
    );
    return Payment(txnId, id, bill.due, bill.amount);
  }

  Future<void> undoPayment(Payment p) async {
    await deleteTxn(p.txnId);
    await _writeBill(
      p.billId,
      BillsCompanion(
        nextDue: Value(p.previousDue),
        amount: Value(p.previousAmount.minor),
      ),
    );
  }

  Future<List<SetAsideRow>> setAsides() =>
      (db.select(db.setAsides)..where((s) => s.deletedAt.isNull())).get();

  Future<String> addSetAside(String name, Money amount) async {
    if (amount.minor <= 0) throw ArgumentError.value(amount, 'amount');
    final id = newId();
    await db
        .into(db.setAsides)
        .insert(
          SetAsidesCompanion.insert(id: id, name: name, amount: amount.minor),
        );
    await changed();
    return id;
  }

  Future<void> removeSetAside(String id) async {
    await (db.update(db.setAsides)..where((s) => s.id.equals(id))).write(
      SetAsidesCompanion(deletedAt: Value(clock().millisecondsSinceEpoch)),
    );
    await changed();
  }

  /// Today's expenses that the daily amount is for.
  Future<Money> _spentFromDaily() async {
    final r = await db
        .customSelect(
          '''
      SELECT COALESCE(SUM(MAX(0, COALESCE(t.my_share, t.amount)
        - (SELECT COALESCE(SUM(r.amount), 0) FROM txn r
           WHERE r.refund_of = t.id AND r.deleted_at IS NULL))
        * COALESCE(t.home_minor, t.amount) / t.amount), 0) AS total
      FROM txn t LEFT JOIN category c ON c.id = t.category_id
      WHERE t.deleted_at IS NULL AND t.kind = 'expense' AND t.bill_id IS NULL
        AND COALESCE(c.counts_safe, 1) = 1 AND t.local_day = ?
        AND t.home_minor IS NULL''',
          variables: [Variable(today)],
        )
        .getSingle();
    return Money(r.read<int>('total'));
  }

  Future<Plan> plan() async {
    final now = clock();
    final (cycle, anchor) = await payday();
    final next = nextPayday(cycle, anchor, now);
    final end = dayOf(next);

    var spendable = 0, cardDue = 0;
    final all = await accounts();
    for (final a in all) {
      if (a.type == AccountType.card) {
        if (a.balance.isNegative) {
          // Instalments not yet billed are not due yet.
          final unbilled = (await cardStatus(a.id)).unbilled.minor;
          final owed = -a.balance.minor - unbilled;
          // In home money at today's rate.
          if (owed > 0) cardDue += owed * a.home.minor ~/ a.balance.minor;
        }
      } else if (a.spendable && a.currency == null) {
        spendable += a.balance.minor;
      }
    }
    var due = 0;

    /// Spendable money leaving for somewhere that is not. A card payment is
    /// left out, as the card's due is already held back.
    bool setsAside(BillView b) {
      final from = all.where((a) => a.id == b.accountId).firstOrNull;
      final to = all.where((a) => a.id == b.toAccountId).firstOrNull;
      return (from?.spendable ?? false) &&
          to != null &&
          !to.spendable &&
          to.type != AccountType.card;
    }

    for (final b in await bills()) {
      if (b.kind == TxnKind.income) continue;
      if (b.kind == TxnKind.transfer && !setsAside(b)) continue;
      var date = parseDay(b.due);
      // Bounded, so a very old overdue bill cannot loop for long.
      for (var i = 0; i < 60 && dayOf(date).compareTo(end) < 0; i++) {
        due += b.amount.minor;
        date = nextDue(b.frequency, date, b.dayOfMonth);
      }
    }
    for (final loan in await loans()) {
      for (final i in loan.schedule) {
        if (dayOf(i.due).compareTo(end) >= 0) break;
        due += i.principal + i.interest;
      }
    }
    var youOwe = 0;
    for (final p in await people()) {
      if (p.balance.isNegative) youOwe -= p.balance.minor;
    }
    final aside =
        (await setAsides()).fold(0, (s, a) => s + a.amount) +
        (await heldForGoals()).minor;
    final spent = await _spentFromDaily();

    return Plan(
      spendable: Money(spendable),
      bills: Money(due),
      cardDue: Money(cardDue),
      youOwe: Money(youOwe),
      setAside: Money(aside),
      spentToday: spent,
      payday: next,
      result: safeToSpend(
        spendable: Money(spendable),
        bills: Money(due),
        cardDue: Money(cardDue + youOwe),
        setAside: Money(aside),
        spentToday: spent,
        today: now,
        payday: next,
      ),
    );
  }
}
