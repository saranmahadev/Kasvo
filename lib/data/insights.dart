import '../domain/day.dart';
import '../l10n/tr.dart';
import '../domain/money.dart';
import '../domain/period.dart';
import '../domain/reminders.dart';
import 'budgets.dart';
import 'ledger.dart';
import 'loans.dart';
import 'plan.dart';

/// Jobs waiting for the person.
class Inbox {
  const Inbox({
    required this.bills,
    required this.uncategorised,
    required this.repayments,
    required this.unchecked,
  });

  final List<BillView> bills;
  final List<TxnView> uncategorised;

  /// Income whose amount is exactly what a person owes.
  final List<(TxnView, PersonView)> repayments;
  final List<AccountView> unchecked;

  int get count =>
      bills.length +
      uncategorised.length +
      repayments.length +
      unchecked.length;
}

class CategoryLine {
  const CategoryLine(this.name, this.icon, this.spent, this.before, this.limit);

  final String name, icon;
  final Money spent, before;
  final Money? limit;
}

class Review {
  const Review(this.total, this.before, this.categories, this.regrets);

  final Money total, before;

  /// Largest first.
  final List<CategoryLine> categories;
  final List<TxnView> regrets;
}

const _checkEveryDays = 30;

extension Insights on Ledger {
  Future<Inbox> inbox() async {
    final now = clock();
    String ago(int days) =>
        dayOf(DateTime(now.year, now.month, now.day - days));
    final soon = dayOf(DateTime(now.year, now.month, now.day + 3));
    final recent = await txns(from: ago(30), to: today);
    final other = (await categories())
        .where((c) => c.icon == Ledger.otherIcon)
        .firstOrNull
        ?.id;
    final owing = [
      for (final p in await people())
        if (p.balance.minor > 0) p,
    ];
    final unchecked = <AccountView>[];
    for (final a in await accounts()) {
      final checked = await setting('checked.${a.id}');
      final created = await (db.select(
        db.accounts,
      )..where((x) => x.id.equals(a.id))).getSingle();
      final since =
          checked ??
          dayOf(DateTime.fromMillisecondsSinceEpoch(created.createdAt));
      if (since.compareTo(ago(_checkEveryDays)) < 0) unchecked.add(a);
    }
    return Inbox(
      bills: [
        for (final b in await bills())
          if (b.due.compareTo(soon) <= 0) b,
      ],
      uncategorised: [
        for (final t in recent)
          if (t.kind == TxnKind.expense && t.categoryId == other) t,
      ],
      repayments: [
        for (final t in recent)
          if (t.kind == TxnKind.income && t.currency == null)
            for (final p in owing)
              if (p.balance == t.amount) (t, p),
      ],
      unchecked: unchecked,
    );
  }

  /// Replaces an income with the repayment it really was.
  Future<void> asRepayment(String txnId, String personId) async {
    final t = await txn(txnId);
    if (t == null || t.kind != TxnKind.income) return;
    await deleteTxn(txnId);
    await settle(personId, t.amount, accountId: t.accountId);
  }

  /// Records the difference between the books and the [actual] balance.
  Future<void> checkBalance(String accountId, Money actual) async {
    final account = (await accounts()).firstWhere((a) => a.id == accountId);
    final difference = actual - account.balance;
    if (difference.minor != 0) {
      await addTxn(
        TxnDraft(
          kind: TxnKind.adjustment,
          amount: difference,
          accountId: accountId,
          title: tr('Balance fix'),
        ),
      );
    }
    await setSetting('checked.$accountId', today);
  }

  /// The month holding [month] against the one before it.
  Future<Review> review(DateTime month) async {
    final (from, to) = monthRange(month);
    final (before, beforeTo) = monthRange(
      DateTime(month.year, month.month - 1),
    );
    Future<Map<String?, Money>> byCategory(String a, String b) async {
      final out = <String?, Money>{};
      final parents = {
        for (final c in await categories()) c.id: c.parentId ?? c.id,
      };
      for (final t in await txns(from: a, to: b, kind: TxnKind.expense)) {
        final key = parents[t.categoryId] ?? t.categoryId;
        out[key] = (out[key] ?? Money.zero) + t.spending;
      }
      return out;
    }

    final now = await byCategory(from, to);
    final then = await byCategory(before, beforeTo);
    final limits = {
      for (final b in await budgets())
        if (b.period == BudgetPeriod.month && b.categoryId != null)
          b.categoryId!: b.amount,
    };
    final lines = [
      for (final c in await categories())
        if (now.containsKey(c.id) || then.containsKey(c.id))
          CategoryLine(
            c.name,
            c.icon,
            now[c.id] ?? Money.zero,
            then[c.id] ?? Money.zero,
            limits[c.id],
          ),
    ]..sort((a, b) => b.spent.compareTo(a.spent));
    return Review(await spent(from, to), await spent(before, beforeTo), lines, [
      for (final t in await txns(from: from, to: to, kind: TxnKind.expense))
        if (t.worth == false) t,
    ]);
  }

  Future<List<Reminder>> reminders() async {
    final checkIn = int.tryParse(await setting('remind.checkin') ?? '');
    final billsOn = await setting('remind.bills') == 'yes';
    final logged = (await txns(from: today, to: today, limit: 1)).isNotEmpty;
    DateTime? backupDue;
    if (await setting('remind.backup') == 'yes') {
      final last = await setting('backup.last');
      final from = last == null ? clock() : parseDay(last);
      backupDue = DateTime(from.year, from.month, from.day + 30);
    }
    return reminderPlan(
      backupDue: backupDue,
      now: clock(),
      checkIn: checkIn,
      loggedToday: logged,
      billDays: [
        if (billsOn)
          for (final b in await bills())
            if (b.kind == TxnKind.expense) parseDay(b.due),
        if (billsOn)
          for (final l in await loans())
            if (l.left.minor > 0) parseDay(l.nextDue),
      ],
    );
  }
}
