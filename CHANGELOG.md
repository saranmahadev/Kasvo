# Changelog

## 1.0.0

The first release of Kasvo.

- Accounts, cards, loans, transfers and a keypad to add an expense quickly.
- Split bills: only your share counts, and what others owe is tracked until paid.
- Budgets, repeating money, goals, net worth and a safe-to-spend amount for today.
- Reports, a PDF, CSV import and export, and encrypted backups.
- English and Tamil, widgets and reminders. No internet permission.

## Before 1.0.0

Development history, kept for reference.

### Toward 1.0.0
- The app ID is now `in.saranmahadev.kasvo`. An earlier install counts as a different app: back up in it, install the new one and restore. Licensed under MIT. The site is hosted on Firebase.
- Profile links to the privacy policy and lists open-source licences.
- Phone-to-phone transfer no longer copies data the new phone could not open.
- A site and the Google Play listing, images and bundle build.

### 1.2.0
Installs over 1.0.5 and keeps your records.

- Fresh green theme, with a colour for every category.
- A profile card with your name, picture and 36 backgrounds. Settings and money
  setup are gathered there.
- A new welcome with three clear ways in, and a name step.
- Goals now hold part of an account, in priority order; they shrink when the
  balance falls and refill when money returns. "I bought it" closes a goal.
- Reports with a ring chart and a page for each category, account, tag and place;
  trends of up to all your months; both open from Activity.
- Streaks with rest days and nine levels, "No spend today", and 36 awards with a
  year shelf. Awards can be turned off.
- Form warnings no longer cover the Save button.

### 1.0.5
- **Fresh start.** The database and backup format start again and old code is
  gone. Uninstall any earlier build first: its data and backups cannot be read.

### 1.0.4

- Removed: templates, month review, milestones, deposits and assets, extra
  books and foreign currencies. Their records stay in the database and in
  backups. Past entries of a foreign account count at their home value; the
  account itself no longer shows. Reports now lists what was not worth it.
- Quicker Home and history (refunds are indexed; schema 11), and screens no
  longer re-read on every redraw.

### 1.0.3

- Set-asides are removed, from setup and everywhere else. Money already set
  aside is now a goal of the same name.

### 1.0.2

- A new app icon after Moment's: soft orbs, a pane of glass and three rising dots,
  also on the loading screen, with a themed icon for Android 13 and later.

### 1.0.1

- A calmer Money tab: the spendable figure with net worth, your accounts, and
  four planning tiles. Payday, categories, templates, deposits and hidden
  accounts moved under Manage.

### 1.0.0

The first stable release. The 1.1.0 to 1.10.0 entries below were build
milestones that were never published; 1.0.0 contains all of them. The build
number keeps rising (21), so it installs over any earlier test build.

- A balance check keeps its sign; hiding an account asks first and can be
  restored; double taps no longer pay or create twice.
- Setup can go back, never drops what was typed, and asks for a bill's day.
- Quick add fits small phones; Home asks for money before calling it spending.
- Bank CSV files with extra lines, Dr/Cr columns or `Rs.` amounts are read;
  old statements no longer change today's balance.
- Large text no longer breaks rows, reports or the calendar.
- End-to-end, random-operation and every-screen tests.

### 1.10.0
- Sound and touch: gentle cues that answer what you do, each with its own switch.

### 1.9.0
- Side rail and centred layouts for tablets and foldables

### 1.8.0
- English and Tamil, chosen in setup or Settings (Tamil wording needs a native speaker's review)

### 1.7.0
- Widgets for today, budget and next bill; milestones and festival greetings

### 1.6.0
- Foreign currencies with your own rates, and separate encrypted books

### 1.5.0
- Reports by category, account, tag, place and person; trends, money flow, calendar and PDF

### 1.4.0
- Sub-categories, tags, places, templates and receipt photos

### 1.3.0
- Savings goals, fixed deposits, other assets and net worth

### 1.2.0
- Credit card statements and instalment plans; loans with schedules

### 1.1.0
- Budgets with alerts, planned against actual; repeating income and transfers

### Unreleased
- Phase 0: Flutter project, light and dark themes, money, split and safe-to-spend calculations, encrypted database with its key in the Android Keystore, five-position shell.
- Phase 1: accounts, categories, expenses, income, transfers, monthly activity with search, edit, repeat and undo.
- Phase 2: keypad quick entry with sums, usual purchases, remembered category and account, undo, Home with today and recent.
- Phase 3: people, splits, someone else paid, owed and owing, part payments, refunds, reminder through the share sheet.
- Phase 4: recurring bills with pay and undo, payday cycles, set-asides, daily amount with breakdown, affordability check, over-budget state.
- Phase 5: loading screen, intro, guided setup with resume, sample data, settings, PIN with backoff, fingerprint, auto-lock, screenshot block, hidden amounts.
- Phase 6: CSV import with mapping, duplicate check and undo, CSV export, passphrase-encrypted backup and restore, delete everything.
- Phase 7: to-review list, repayment matching, balance check, category limits, month review, worth-it tag, local reminders, widget, shortcut and quick settings tile.
- Phase 8: app icon and launch screen, release signing from a supplied key, manual release build workflow, large-text fix, immediate re-lock, import no longer repeats transfers and repayments, stronger backup key.
- Setup: frequent categories, reminders, appearance and first backup steps; light or dark setting; reminder tones; set-aside shortcut when over.
