import 'package:drift/drift.dart';

import '../domain/day.dart';
import '../domain/loan.dart';
import '../domain/money.dart';
import '../domain/schedule.dart';
import 'database.dart';
import 'ledger.dart';

class LoanView {
  const LoanView({
    required this.id,
    required this.name,
    required this.principal,
    required this.left,
    required this.emi,
    required this.rateBp,
    required this.months,
    required this.paidCount,
    required this.nextDue,
    required this.payFrom,
    required this.schedule,
  });

  /// Also the id of the account that holds what is left.
  final String id, name, nextDue;
  final String? payFrom;
  final Money principal, left, emi;
  final int rateBp, months, paidCount;
  final List<Instalment> schedule;

  Money get repaid => principal - left;
  Money get interestToCome => Money(schedule.fold(0, (s, i) => s + i.interest));
}

class LoanPayment {
  const LoanPayment(this.txnId, this.loanId, this.previousDue);

  final String txnId, loanId, previousDue;
}

extension Loans on Ledger {
  Future<String> addLoan({
    required String name,
    required Money principal,
    required int rateBp,
    required int months,
    required DateTime firstDue,
    String? payFrom,
  }) async {
    if (principal.minor <= 0 || months < 1 || months > 600 || rateBp < 0) {
      throw ArgumentError('bad loan');
    }
    final emi = emiFor(principal.minor, rateBp, months);
    final all = schedule(principal.minor, rateBp, emi, firstDue, firstDue.day);
    final now = clock();
    final day = DateTime(now.year, now.month, now.day);
    // Instalments before today were paid before Kasvo knew of the loan.
    final paid = all.where((i) => i.due.isBefore(day)).length;
    final left = paid == 0 ? principal.minor : all[paid - 1].after;
    final next = paid < all.length ? all[paid].due : all.last.due;
    final id = await addAccount(
      name: name,
      type: AccountType.loan,
      opening: Money(left),
      spendable: false,
    );
    await db
        .into(db.loans)
        .insert(
          LoansCompanion.insert(
            id: id,
            principal: principal.minor,
            rateBp: rateBp,
            months: months,
            emi: emi,
            nextDue: dayOf(next),
            dayOfMonth: firstDue.day,
            payFrom: Value(payFrom),
          ),
        );
    await changed();
    return id;
  }

  Future<List<LoanView>> loans() async {
    final left = {
      for (final a in await accounts(loans: true))
        if (a.type == AccountType.loan) a.id: a,
    };
    return [
      for (final r in await db.select(db.loans).get())
        if (left[r.id] case final account?)
          () {
            final owed = account.balance.isNegative
                ? -account.balance.minor
                : 0;
            final rest = schedule(
              owed,
              r.rateBp,
              r.emi,
              parseDay(r.nextDue),
              r.dayOfMonth,
            );
            return LoanView(
              id: r.id,
              name: account.name,
              principal: Money(r.principal),
              left: Money(owed),
              emi: Money(r.emi),
              rateBp: r.rateBp,
              months: r.months,
              paidCount: (r.months - rest.length).clamp(0, r.months),
              nextDue: r.nextDue,
              payFrom: r.payFrom,
              schedule: rest,
            );
          }(),
    ];
  }

  Future<void> _setDue(String id, String day) async {
    await (db.update(db.loans)..where((l) => l.id.equals(id))).write(
      LoansCompanion(nextDue: Value(day)),
    );
    await changed();
  }

  Future<String> _from(LoanView loan, String? given) async {
    final open = [for (final a in await accounts()) a.id];
    return given ??
        [
          loan.payFrom,
          await lastAccountId(),
        ].whereType<String>().where(open.contains).firstOrNull ??
        open.first;
  }

  /// The next instalment: principal to the loan, interest as its fee.
  Future<LoanPayment> payLoan(String id, {String? accountId}) async {
    final loan = (await loans()).firstWhere((l) => l.id == id);
    final next = loan.schedule.first;
    final txnId = await addTxn(
      TxnDraft.transfer(
        Money(next.principal),
        await _from(loan, accountId),
        id,
        fee: Money(next.interest),
        title: loan.name,
        billId: id,
      ),
    );
    final day = parseDay(loan.nextDue);
    final row = await (db.select(
      db.loans,
    )..where((l) => l.id.equals(id))).getSingle();
    await _setDue(id, dayOf(nextDue(Frequency.monthly, day, row.dayOfMonth)));
    return LoanPayment(txnId, id, loan.nextDue);
  }

  Future<void> undoLoanPayment(LoanPayment p) async {
    await deleteTxn(p.txnId);
    await _setDue(p.loanId, p.previousDue);
  }

  /// Money paid on top: all of it comes off what is left.
  Future<void> payLoanExtra(
    String id,
    Money amount, {
    String? accountId,
  }) async {
    final loan = (await loans()).firstWhere((l) => l.id == id);
    if (amount.minor <= 0 || amount.minor > loan.left.minor) {
      throw ArgumentError.value(amount, 'amount');
    }
    await addTxn(
      TxnDraft.transfer(
        amount,
        await _from(loan, accountId),
        id,
        title: loan.name,
      ),
    );
  }
}
