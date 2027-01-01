/// The database as 1.0.5 made it, for upgrade tests. Never edit.
const _v1 = <String>[
  r'''CREATE TABLE "account" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "type" TEXT NOT NULL, "opening" INTEGER NOT NULL, "spendable" INTEGER NOT NULL CHECK ("spendable" IN (0, 1)), "created_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, "credit_limit" INTEGER NULL, "statement_day" INTEGER NULL, "due_day" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "bill" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "amount" INTEGER NOT NULL, "frequency" TEXT NOT NULL, "next_due" TEXT NOT NULL, "day_of_month" INTEGER NOT NULL, "account_id" TEXT NULL, "category_id" TEXT NULL, "deleted_at" INTEGER NULL, "kind" TEXT NOT NULL DEFAULT 'expense', "to_account_id" TEXT NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "budget" ("id" TEXT NOT NULL, "amount" INTEGER NOT NULL, "period" TEXT NOT NULL, "category_id" TEXT NULL, "from_day" TEXT NULL, "to_day" TEXT NULL, "carry" INTEGER NOT NULL DEFAULT 0 CHECK ("carry" IN (0, 1)), "alerts" INTEGER NOT NULL DEFAULT 1 CHECK ("alerts" IN (0, 1)), "on_payday" INTEGER NOT NULL DEFAULT 0 CHECK ("on_payday" IN (0, 1)), "created_day" TEXT NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "category" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "icon" TEXT NOT NULL, "counts_safe" INTEGER NOT NULL DEFAULT 1 CHECK ("counts_safe" IN (0, 1)), "sort" INTEGER NOT NULL, "deleted_at" INTEGER NULL, "parent_id" TEXT NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "goal" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "target" INTEGER NOT NULL, "target_day" TEXT NULL, "per_payday" INTEGER NOT NULL, "account_id" TEXT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "goal_entry" ("id" TEXT NOT NULL, "goal_id" TEXT NOT NULL, "amount" INTEGER NOT NULL, "day" TEXT NOT NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "instalment" ("id" TEXT NOT NULL, "account_id" TEXT NOT NULL, "txn_id" TEXT NOT NULL, "name" TEXT NOT NULL, "total" INTEGER NOT NULL, "months" INTEGER NOT NULL, "rate_bp" INTEGER NOT NULL, "first_day" TEXT NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "loan" ("id" TEXT NOT NULL, "principal" INTEGER NOT NULL, "rate_bp" INTEGER NOT NULL, "months" INTEGER NOT NULL, "emi" INTEGER NOT NULL, "next_due" TEXT NOT NULL, "day_of_month" INTEGER NOT NULL, "pay_from" TEXT NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "person" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "created_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "receipt" ("txn_id" TEXT NOT NULL, "data" BLOB NOT NULL, PRIMARY KEY ("txn_id"))''',
  r'''CREATE TABLE "setting" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"))''',
  r'''CREATE TABLE "settlement" ("id" TEXT NOT NULL, "person_id" TEXT NOT NULL, "amount" INTEGER NOT NULL, "account_id" TEXT NULL, "at_ms" INTEGER NOT NULL, "local_day" TEXT NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "share" ("txn_id" TEXT NOT NULL, "person_id" TEXT NOT NULL, "amount" INTEGER NOT NULL, PRIMARY KEY ("txn_id", "person_id"))''',
  r'''CREATE TABLE "tag" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "txn" ("id" TEXT NOT NULL, "kind" TEXT NOT NULL, "amount" INTEGER NOT NULL, "account_id" TEXT NOT NULL, "to_account_id" TEXT NULL, "fee" INTEGER NOT NULL DEFAULT 0, "category_id" TEXT NULL, "title" TEXT NOT NULL DEFAULT '', "note" TEXT NOT NULL DEFAULT '', "at_ms" INTEGER NOT NULL, "offset_min" INTEGER NOT NULL, "local_day" TEXT NOT NULL, "created_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, "my_share" INTEGER NULL, "paid_by" TEXT NULL, "refund_of" TEXT NULL, "bill_id" TEXT NULL, "worth" INTEGER NULL CHECK ("worth" IN (0, 1)), "place" TEXT NOT NULL DEFAULT '', PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "txn_tag" ("txn_id" TEXT NOT NULL, "tag_id" TEXT NOT NULL, PRIMARY KEY ("txn_id", "tag_id"))''',
  r'''CREATE INDEX txn_day ON txn (local_day)''',
  r'''CREATE INDEX txn_refund ON txn (refund_of) WHERE refund_of IS NOT NULL''',
];

/// Builds a 1.0.5 database holding [rows].
void schemaV1(dynamic raw, [List<String> rows = const []]) {
  for (final sql in [..._v1, ...rows, 'PRAGMA user_version = 1']) {
    raw.execute(sql);
  }
}
