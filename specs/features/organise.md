# Sub-categories, tags, places and receipts

Boards: `MoreDetails`, `SubCategories`, `Receipt`.

Data (schema 9): `category.parent_id`, `txn.place`, `tag`, `txn_tag`, `receipt` (image bytes).

- [x] ORG-1 A category can sit under another; its budget, filters and reviews include what is under it
- [x] ORG-2 An expense can carry tags and a place, kept when edited elsewhere and found by search
- [x] ORG-4 A receipt photo is stored in the encrypted database and travels in backups
- [x] ORG-5 Tags, place, and receipt are optional: a plain entry takes no more taps
- [x] ORG-6 The CSV export includes place and tags
