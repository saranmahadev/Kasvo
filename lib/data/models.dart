import '../domain/money.dart';
import '../l10n/tr.dart';

enum AccountType {
  bank('Bank'),
  cash('Cash'),
  card('Card'),
  wallet('Wallet'),
  savings('Savings'),
  loan('Loan');

  const AccountType(this.label);
  final String label;
}

enum TxnKind {
  expense('Expense'),
  income('Income'),
  transfer('Transfer'),
  adjustment('Balance fix'),
  refund('Refund');

  const TxnKind(this.label);
  final String label;
}

class AccountView {
  const AccountView({
    required this.id,
    required this.name,
    required this.type,
    required this.opening,
    required this.balance,
    required this.spendable,
    this.currency,
    Money? home,
  }) : home = home ?? balance;

  final String id, name;
  final AccountType type;
  final Money opening, balance;

  /// Null is the book's own currency.
  final String? currency;

  /// [balance] in home money at today's rate.
  final Money home;
  final bool spendable;
}

/// What a form, an import or a repeat wants saved.
class TxnDraft {
  const TxnDraft({
    required this.kind,
    required this.amount,
    required this.accountId,
    this.toAccountId,
    this.fee = Money.zero,
    this.categoryId,
    this.title = '',
    this.note = '',
    this.at,
    this.myShare,
    this.paidBy,
    this.shares = const {},
    this.refundOf,
    this.billId,
    this.tags,
    this.place,
    this.homeAmount,
    this.toAmount,
    this.orig,
  });

  const TxnDraft.expense(
    this.amount,
    this.accountId, {
    this.categoryId,
    this.title = '',
    this.note = '',
    this.at,
    this.myShare,
    this.paidBy,
    this.shares = const {},
    this.billId,
    this.tags,
    this.place,
    this.homeAmount,
    this.orig,
  }) : toAmount = null,
       kind = TxnKind.expense,
       toAccountId = null,
       fee = Money.zero,
       refundOf = null;

  const TxnDraft.income(
    this.amount,
    this.accountId, {
    this.title = '',
    this.note = '',
    this.at,
    this.billId,
  }) : homeAmount = null,
       toAmount = null,
       orig = null,
       tags = null,
       place = null,
       kind = TxnKind.income,
       categoryId = null,
       toAccountId = null,
       fee = Money.zero,
       myShare = null,
       paidBy = null,
       shares = const {},
       refundOf = null;

  const TxnDraft.transfer(
    this.amount,
    this.accountId,
    this.toAccountId, {
    this.fee = Money.zero,
    this.title = '',
    this.note = '',
    this.at,
    this.billId,
    this.toAmount,
  }) : homeAmount = null,
       orig = null,
       tags = null,
       place = null,
       kind = TxnKind.transfer,
       categoryId = null,
       myShare = null,
       paidBy = null,
       shares = const {},
       refundOf = null;

  final TxnKind kind;
  final Money amount, fee;
  final String accountId, title, note;
  final String? toAccountId, categoryId;

  /// Local time; now if null.
  final DateTime? at;

  /// What each other person owes on an expense you paid.
  final Map<String, Money> shares;

  /// Your part when [paidBy] someone else; otherwise worked out from [shares].
  final Money? myShare;
  final String? paidBy, refundOf, billId;

  /// Null leaves what is already stored.
  final List<String>? tags;
  final String? place;

  /// The value in home money, if not worked out from the rate; and what
  /// arrived in a transfer between currencies.
  final Money? homeAmount, toAmount;

  /// A price in another currency, paid from a home account.
  final (String, Money)? orig;
}

class TxnView {
  const TxnView({
    required this.id,
    required this.kind,
    required this.amount,
    required this.fee,
    required this.accountId,
    required this.accountName,
    required this.toAccountId,
    required this.toAccountName,
    required this.categoryId,
    required this.categoryName,
    required this.categoryIcon,
    required this.title,
    required this.note,
    required this.at,
    required this.day,
    required this.share,
    this.refunded = Money.zero,
    this.paidBy,
    this.paidByName,
    this.shares = const {},
    this.refundOf,
    this.billId,
    this.worth,
    this.place = '',
    this.tags = const {},
    this.currency,
    this.homeAmount,
    this.toAmount,
    this.orig,
  });

  /// The account's currency, if not the book's own.
  final String? currency;
  final Money? homeAmount, toAmount;
  final (String, Money)? orig;

  /// [part] of [amount] in home money, at the rate this entry was made.
  Money toHome(Money part) => homeAmount == null || amount.minor == 0
      ? part
      : Money(part.minor * homeAmount!.minor ~/ amount.minor);

  final bool? worth;
  final String place;

  /// Tag names by id.
  final Map<String, String> tags;

  /// Your part before refunds; equals [amount] unless shared.
  final Money share;
  final Money refunded;
  final String? paidBy, paidByName, refundOf, billId;
  final Map<String, Money> shares;

  bool get isShared => paidBy != null || shares.isNotEmpty;

  /// What this adds to spending.
  Money get spending => switch (kind) {
    TxnKind.expense =>
      share.minor > refunded.minor ? toHome(share - refunded) : Money.zero,
    TxnKind.transfer => toHome(fee),
    _ => Money.zero,
  };

  final String id, accountId, accountName, title, note, day;
  final String? toAccountId, toAccountName;
  final String? categoryId, categoryName, categoryIcon;
  final TxnKind kind;
  final Money amount, fee;
  final DateTime at;

  /// What to call it in a list.
  String get label => title.isNotEmpty
      ? title
      : switch (kind) {
          TxnKind.transfer => trf('Transfer to {name}', {
            'name': toAccountName ?? '',
          }),
          TxnKind.refund => tr('Refund'),
          _ => categoryName ?? tr(kind.label),
        };

  TxnDraft toDraft({DateTime? at}) => TxnDraft(
    kind: kind,
    amount: amount,
    accountId: accountId,
    toAccountId: toAccountId,
    fee: fee,
    categoryId: categoryId,
    title: title,
    note: note,
    at: at,
    myShare: paidBy == null ? null : share,
    paidBy: paidBy,
    shares: shares,
    refundOf: refundOf,
    billId: billId,
    tags: tags.keys.toList(),
    place: place,
    toAmount: toAmount,
    orig: orig,
  );
}

/// An expense logged often enough to offer as one tap.
class Usual {
  const Usual({
    required this.title,
    required this.amount,
    required this.accountId,
    required this.categoryId,
  });

  final String title, accountId;
  final String? categoryId;
  final Money amount;
}

/// Someone you share costs with. A positive [balance] means they owe you.
class PersonView {
  const PersonView({
    required this.id,
    required this.name,
    required this.balance,
  });

  final String id, name;
  final Money balance;
}

class SettlementView {
  const SettlementView({
    required this.id,
    required this.amount,
    required this.day,
  });

  final String id, day;
  final Money amount;
}

class SettlementRecord {
  const SettlementRecord({
    required this.day,
    required this.amount,
    required this.personName,
    required this.accountName,
    this.accountId,
  });

  final String day, personName, accountName;
  final String? accountId;
  final Money amount;
}
