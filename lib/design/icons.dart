import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

const categoryIcons = <String, IconData>{
  'food': Icons.restaurant,
  'grocery': Icons.local_grocery_store_outlined,
  'travel': Icons.directions_bus_outlined,
  'bills': Icons.receipt_long_outlined,
  'shopping': Icons.shopping_bag_outlined,
  'health': Icons.favorite_outline,
  'fun': Icons.local_activity_outlined,
  'home': Icons.cottage_outlined,
  'pets': Icons.pets_outlined,
  'study': Icons.school_outlined,
  'gift': Icons.card_giftcard,
  'other': Icons.category_outlined,
};

IconData categoryIcon(String? key) => categoryIcons[key] ?? Icons.category;

IconData accountIcon(AccountType type) => switch (type) {
  AccountType.bank => Icons.account_balance_outlined,
  AccountType.cash => Icons.payments_outlined,
  AccountType.card => Icons.credit_card,
  AccountType.wallet => Icons.account_balance_wallet_outlined,
  AccountType.savings => Icons.savings_outlined,
  AccountType.loan => Icons.directions_car_outlined,
};

IconData txnIcon(TxnView t) => switch (t.kind) {
  TxnKind.expense => categoryIcon(t.categoryIcon),
  TxnKind.income => Icons.south_west,
  TxnKind.transfer => Icons.swap_horiz,
  TxnKind.adjustment => Icons.tune,
  TxnKind.refund => Icons.undo,
};
