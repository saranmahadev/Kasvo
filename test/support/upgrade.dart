/// The tables of a schema 5 database, as version 0.9.0 made them.
const _v5 = [
  r'''CREATE TABLE "setting" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"))''',
  r'''CREATE TABLE "account" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "type" TEXT NOT NULL, "opening" INTEGER NOT NULL, "spendable" INTEGER NOT NULL CHECK ("spendable" IN (0, 1)), "created_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "category" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "icon" TEXT NOT NULL, "limit_minor" INTEGER NULL, "counts_safe" INTEGER NOT NULL DEFAULT 1 CHECK ("counts_safe" IN (0, 1)), "sort" INTEGER NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "txn" ("id" TEXT NOT NULL, "kind" TEXT NOT NULL, "amount" INTEGER NOT NULL, "account_id" TEXT NOT NULL, "to_account_id" TEXT NULL, "fee" INTEGER NOT NULL DEFAULT 0, "category_id" TEXT NULL, "title" TEXT NOT NULL DEFAULT '', "note" TEXT NOT NULL DEFAULT '', "at_ms" INTEGER NOT NULL, "offset_min" INTEGER NOT NULL, "local_day" TEXT NOT NULL, "created_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, "my_share" INTEGER NULL, "paid_by" TEXT NULL, "refund_of" TEXT NULL, "bill_id" TEXT NULL, "worth" INTEGER NULL CHECK ("worth" IN (0, 1)), PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "person" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "created_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "share" ("txn_id" TEXT NOT NULL, "person_id" TEXT NOT NULL, "amount" INTEGER NOT NULL, PRIMARY KEY ("txn_id", "person_id"))''',
  r'''CREATE TABLE "settlement" ("id" TEXT NOT NULL, "person_id" TEXT NOT NULL, "amount" INTEGER NOT NULL, "account_id" TEXT NULL, "at_ms" INTEGER NOT NULL, "local_day" TEXT NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "bill" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "amount" INTEGER NOT NULL, "frequency" TEXT NOT NULL, "next_due" TEXT NOT NULL, "day_of_month" INTEGER NOT NULL, "account_id" TEXT NULL, "category_id" TEXT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE TABLE "set_aside" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "amount" INTEGER NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"))''',
  r'''CREATE INDEX txn_day ON txn (local_day)''',
];

void schemaV5(dynamic raw, [List<String> rows = const []]) {
  for (final s in [..._v5, ...rows, 'PRAGMA user_version = 5']) {
    raw.execute(s);
  }
}
