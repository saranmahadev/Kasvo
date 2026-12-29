import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/wealth.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/reminders.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

ThemeMode mode(WidgetTester t) =>
    t.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

void main() {
  testWidgets('SET-6 SET-7 habits and first backup', (t) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await h.ledger.setSetting('setup.step', 'habits');
    await h.start(t, setUp: false);
    expect(find.text('6 of 7'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('choice-Health')));
    await tapAndSettle(t, find.text('Evening check-in'));
    await tapAndSettle(t, find.byKey(const Key('choice-Dark')));
    expect(mode(t), ThemeMode.dark);
    await tapAndSettle(t, find.text('Continue'));
    expect((await h.ledger.categories()).first.icon, 'health');
    expect(h.device.reminders, isNotEmpty);

    expect(find.text('7 of 7'), findsOneWidget);
    await tapAndSettle(t, find.text('Remind me to back up'));
    await t.enterText(find.byKey(const Key('passphrase')), 'long enough');
    await t.enterText(find.byKey(const Key('passphrase-again')), 'long enough');
    await tapAndSettle(t, find.text('Save first backup'));
    expect(h.device.saved.keys.single, endsWith('.kasvo'));
    expect(find.text('You’re ready'), findsOneWidget);
    expect(await h.ledger.setting('remind.backup'), 'yes');
  });

  test('SET-7 the backup reminder', () {
    final list = reminderPlan(
      now: testNow,
      loggedToday: false,
      billDays: const [],
      backupDue: DateTime(2026, 2, 11),
    );
    expect(list.single.at, DateTime(2026, 2, 11, 10));
    // An overdue backup is asked for tomorrow, not dropped.
    final late = reminderPlan(
      now: testNow,
      loggedToday: false,
      billDays: const [],
      backupDue: DateTime(2025, 1, 1),
    );
    expect(late.single.at, DateTime(2026, 1, 13, 10));
  });

  testWidgets('SET-8 over today and reminder tone', (t) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final a = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: const Money(1000000),
    );
    final g = await h.ledger.addGoal(name: 'Trip', target: const Money(100000));
    await h.ledger.addToGoal(g, const Money(100000));
    final p = await h.ledger.addPerson('Meera');
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(600000),
        a,
        title: 'Phone',
        shares: {p: const Money(50000)},
      ),
    );
    await h.start(t);
    await tapAndSettle(t, find.text('Use money from a goal'));
    expect(find.text('Trip'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('tab-shared')));
    await tapAndSettle(t, find.text('Meera'));
    await tapAndSettle(t, find.byKey(const Key('remind')));
    await tapAndSettle(t, find.byKey(const Key('choice-Short')));
    await tapAndSettle(t, find.text('Share message'));
    expect(h.device.shared.single, 'Meera: ₹500 pending.');
  });
}
