// The whole app on a real engine with the real encrypted database on disk.
// Device features are faked. Run with scripts/e2e.sh.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kasvo/app/bootstrap.dart';
import 'package:kasvo/app/deps.dart';
import 'package:kasvo/data/awards.dart';
import 'package:kasvo/data/habit.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/data/profile.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../test/support/fake_device.dart';

final device = FakeDevice();
late Deps deps;

/// Starts the app as the phone would, from whatever is on disk.
Future<void> launch(WidgetTester t) async {
  await t.pumpWidget(
    Bootstrap(
      key: UniqueKey(),
      open: () async => deps = await openKasvo(device),
    ),
  );
  await t.pumpAndSettle();
}

/// Closes the app and its database, then starts it again.
Future<void> restart(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await deps.ledger.db.close();
  await launch(t);
}

Future<void> tap(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    // Further down a list that has not built it yet.
    await t.scrollUntilVisible(
      f,
      200,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> tapText(WidgetTester t, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    await t.scrollUntilVisible(
      find.text(text),
      200,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await tap(t, find.text(text).last);
}

Future<void> tapKey(WidgetTester t, String key) => tap(t, find.byKey(Key(key)));

Future<void> fill(WidgetTester t, String key, String text) async {
  final f = find.descendant(
    of: find.byKey(Key(key)),
    matching: find.byType(TextField),
  );
  await t.ensureVisible(f);
  await t.enterText(f, text);
  await t.pumpAndSettle();
}

/// For slow work that draws no frames, such as deriving a key.
Future<void> waitFor(WidgetTester t, Finder f) async {
  for (var i = 0; i < 300 && f.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  await t.pumpAndSettle();
}

Future<void> typeAmount(WidgetTester t, String digits) async {
  for (final k in digits.split('')) {
    await tapKey(t, 'key-$k');
  }
}

Future<void> waitForMessages(WidgetTester t) async {
  await t.pump(const Duration(seconds: 6));
  await t.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = await getApplicationSupportDirectory();
    if (await dir.exists()) {
      for (final f in dir.listSync()) {
        if (p.basename(f.path).startsWith('kasvo')) f.deleteSync();
      }
    }
  });

  testWidgets('E2E a new person sets up, logs, restarts and comes back', (
    t,
  ) async {
    await launch(t);
    await tapText(t, 'Skip intro');
    await tapText(t, 'I’m new here');
    await tapText(t, 'Skip for now'); // name
    await tapText(t, 'Continue'); // currency and payday
    await fill(t, 'balance-Bank', '20000');
    await fill(t, 'balance-Cash', '1500');
    await tapText(t, 'Continue');
    await tapText(t, 'Skip for now'); // bills
    await tapText(t, 'Skip for now'); // PIN
    await tapText(t, 'Continue'); // habits
    await tapText(t, 'Skip for now'); // backup
    await tapText(t, 'Go to Home');
    expect(find.byKey(const Key('screen-home')), findsOneWidget);

    await tapKey(t, 'add');
    await typeAmount(t, '250');
    await tapKey(t, 'save');
    expect((await deps.ledger.txns()).single.amount.minor, 25000);

    await restart(t);
    expect(find.byKey(const Key('screen-home')), findsOneWidget);
    expect((await deps.ledger.txns()).single.amount.minor, 25000);

    // Nothing on disk is readable without the key.
    final dir = await getApplicationSupportDirectory();
    final head = File(p.join(dir.path, 'kasvo.db')).readAsBytesSync();
    expect(String.fromCharCodes(head.take(15)), isNot('SQLite format 3'));
  });

  testWidgets('E2E a shared dinner is split and repaid', (t) async {
    await launch(t);
    final ledger = deps.ledger;
    final arjun = await ledger.addPerson('Arjun');
    final before = (await ledger.plan()).spentToday.minor;
    await tapKey(t, 'add');
    await typeAmount(t, '2000');
    await tapKey(t, 'split');
    await tapKey(t, 'with-Arjun');
    await tapKey(t, 'split-done');
    await tapKey(t, 'save');
    await waitForMessages(t);
    expect((await ledger.plan()).spentToday.minor - before, 100000);

    await tapKey(t, 'tab-shared');
    await tapText(t, 'Arjun');
    await tapKey(t, 'settle');
    await t.enterText(find.byType(TextField).first, '1000');
    await tapKey(t, 'save');
    final person = (await ledger.people()).singleWhere((p) => p.id == arjun);
    expect(person.balance.minor, 0);
  });

  testWidgets('E2E a mistake is deleted and brought back', (t) async {
    await launch(t);
    final count = (await deps.ledger.txns()).length;
    await tapKey(t, 'add');
    await typeAmount(t, '999');
    await tapKey(t, 'save');
    await tapText(t, 'Undo');
    expect((await deps.ledger.txns()).length, count);
  });

  testWidgets('E2E the PIN locks the app after a restart', (t) async {
    await launch(t);
    await deps.lock.setPin('482915');
    await restart(t);
    expect(find.byKey(const Key('screen-home')), findsNothing);
    await typeAmount(t, '111111');
    await waitFor(t, find.text('Wrong PIN'));
    expect(find.text('Wrong PIN'), findsOneWidget);
    await typeAmount(t, '482915');
    await waitFor(t, find.byKey(const Key('screen-home')));
    expect(find.byKey(const Key('screen-home')), findsOneWidget);
    await deps.lock.removePin();
  });

  testWidgets('E2E a backup brings everything back', (t) async {
    await launch(t);
    final before = (await deps.ledger.txns()).length;
    final balances = [
      for (final a in await deps.ledger.accounts()) a.balance.minor,
    ];
    await tapKey(t, 'profile');
    await tapText(t, 'Export and backup');
    await fill(t, 'passphrase', 'correct horse battery');
    await fill(t, 'passphrase-again', 'correct horse battery');
    await tapText(t, 'Save backup');
    for (var i = 0; i < 300 && device.saved.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await t.pump();
    }
    await t.pumpAndSettle();
    device.picked = device.saved.values.last;
    await waitForMessages(t);

    await tapText(t, 'Delete everything');
    await tapText(t, 'Delete');
    expect(await deps.ledger.txns(), isEmpty);

    await tapText(t, 'I’m back');
    await tapText(t, 'Choose a backup file');
    await t.enterText(find.byType(TextField).first, 'correct horse battery');
    await tapText(t, 'Restore');
    await waitFor(t, find.text('Backup restored'));
    await restart(t);
    expect((await deps.ledger.txns()).length, before);
    expect([
      for (final a in await deps.ledger.accounts()) a.balance.minor,
    ], balances);
  });

  testWidgets('E2E the language is kept after a restart', (t) async {
    await launch(t);
    await deps.setLanguage('ta');
    await restart(t);
    expect(deps.languageCode.value, 'ta');
    expect(find.text('Home'), findsNothing);
    await deps.setLanguage('en');
  });

  testWidgets('E2E an old bank statement comes in without moving the balance', (
    t,
  ) async {
    await launch(t);
    final bank = (await deps.ledger.accounts()).first;
    final count = (await deps.ledger.txns()).length;
    device.picked = utf8.encode(
      'MY BANK\nAccount,123\nDate,Narration,Amount,Dr/Cr\n'
      '05/01/2020,Old rent,"Rs. 8,000",DR\n'
      '06/01/2020,Old pay,30000,CR\n',
    );
    await tapKey(t, 'profile');
    await tapText(t, 'Import CSV');
    await tapText(t, 'Choose a file');
    await tapText(t, 'Import 2 rows');
    expect((await deps.ledger.txns()).length, count + 2);
    expect((await deps.ledger.accounts()).first.balance, bank.balance);
    await restart(t);
    expect((await deps.ledger.accounts()).first.balance, bank.balance);
  });

  testWidgets('E2E an account is hidden and restored', (t) async {
    await launch(t);
    final before = (await deps.ledger.accounts()).length;
    await tapKey(t, 'tab-money');
    final row = find.widgetWithText(ListTile, 'Cash').first;
    await tap(t, row);
    await tapKey(t, 'hide-account');
    await tapKey(t, 'confirm');
    expect((await deps.ledger.accounts()).length, before - 1);
    await waitForMessages(t);
    await tapKey(t, 'tab-home');
    await tapKey(t, 'profile');
    await tapText(t, 'Hidden accounts');
    await tapKey(t, 'restore-Cash');
    expect((await deps.ledger.accounts()).length, before);
  });

  testWidgets('E2E starting over goes through setup again, with going back', (
    t,
  ) async {
    await launch(t);
    await deps.erase();
    await t.pumpAndSettle();
    await tapText(t, 'I’m new here');
    await tapText(t, 'Skip for now'); // name
    await tapText(t, 'Continue');
    await fill(t, 'balance-Bank', '₹1,000/-');
    await tapText(t, 'Continue');
    await tapKey(t, 'setup-back');
    await fill(t, 'balance-Bank', '2000');
    await tapText(t, 'Continue');
    await fill(t, 'bill-Rent', '500');
    await fill(t, 'day-Rent', '5');
    await tapText(t, 'Continue');
    expect((await deps.ledger.accounts()).single.balance.minor, 200000);
    expect((await deps.ledger.bills()).single.dayOfMonth, 5);
  });

  testWidgets('E2E sample data, then your own money', (t) async {
    await launch(t);
    await deps.erase();
    // The last journey stopped part-way through setup: begin from new.
    await restart(t);
    await tapText(t, 'Explore with sample data');
    expect((await deps.ledger.txns()), isNotEmpty);
    await tapText(t, 'Start with my own money');
    await tapText(t, 'Erase');
    await tapText(t, 'I’m new here');
    await fill(t, 'name', 'Saran');
    await tapText(t, 'Continue');
    expect((await deps.ledger.profile()).name, 'Saran');
    expect(await deps.ledger.accounts(), isEmpty);
  });

  testWidgets('E2E a goal, the streak, an award and a report', (t) async {
    await launch(t);
    await deps.erase();
    // Start from a clean welcome, as the last journey may have left setup open.
    await restart(t);
    await tapText(t, 'I’m new here');
    await tapText(t, 'Skip for now'); // name
    await tapText(t, 'Continue');
    await fill(t, 'balance-Bank', '20000');
    await tapText(t, 'Continue');
    await tapText(t, 'Skip for now'); // bills
    await tapText(t, 'Skip for now'); // PIN
    await tapText(t, 'Continue'); // habits
    await tapText(t, 'Skip for now'); // backup
    await tapText(t, 'Go to Home');

    await tapKey(t, 'add');
    await typeAmount(t, '250');
    await tapKey(t, 'save');
    await waitForMessages(t);

    await tapKey(t, 'tab-money');
    await tapText(t, 'Goals');
    await tapKey(t, 'add-goal');
    await fill(t, 'goal-name', 'Goa');
    await fill(t, 'goal-target', '5000');
    await fill(t, 'goal-hold', '1000');
    await tapKey(t, 'save');
    expect((await deps.ledger.goals()).single.holding.minor, 100000);
    await t.pageBack();
    await t.pumpAndSettle();

    await tapKey(t, 'tab-home');
    await tapKey(t, 'new-award');
    await tapKey(t, 'show-on-card');
    expect(await deps.ledger.setting('awards.shown'), isNotNull);

    await tapKey(t, 'tab-activity');
    await tapKey(t, 'reports');
    await tapText(t, 'Food');
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();

    await restart(t);
    expect((await deps.ledger.streak()).current, 1);
    expect((await deps.ledger.goals()).single.holding.minor, 100000);
    expect(await deps.ledger.earnedAwards(), isNotEmpty);
  });
}
