import '../domain/money.dart';

enum AccountType {
  bank('Bank'),
  cash('Cash'),
  card('Card'),
  wallet('Wallet'),
  savings('Savings');

  const AccountType(this.label);
  final String label;
}

enum TxnKind {
  expense('Expense'),
  income('Income'),
  transfer('Transfer'),
  adjustment('Balance fix');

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
  });

  final String id, name;
  final AccountType type;
  final Money opening, balance;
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
  });

  const TxnDraft.expense(
    this.amount,
    this.accountId, {
    this.categoryId,
    this.title = '',
    this.note = '',
    this.at,
  }) : kind = TxnKind.expense,
       toAccountId = null,
       fee = Money.zero;

  const TxnDraft.income(
    this.amount,
    this.accountId, {
    this.title = '',
    this.note = '',
    this.at,
  }) : kind = TxnKind.income,
       categoryId = null,
       toAccountId = null,
       fee = Money.zero;

  const TxnDraft.transfer(
    this.amount,
    this.accountId,
    this.toAccountId, {
    this.fee = Money.zero,
    this.title = '',
    this.note = '',
    this.at,
  }) : kind = TxnKind.transfer,
       categoryId = null;

  final TxnKind kind;
  final Money amount, fee;
  final String accountId, title, note;
  final String? toAccountId, categoryId;

  /// Local time; now if null.
  final DateTime? at;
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
  });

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
          TxnKind.transfer => 'Transfer to $toAccountName',
          _ => categoryName ?? kind.label,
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
