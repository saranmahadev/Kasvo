import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/csv_transfer.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/setup/sample.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<Harness> sample() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  await loadSample(h.ledger);
  return h;
}

/// Every place reachable in a tap or two, checked with [check].
Future<void> tour(WidgetTester t, Future<void> Function() check) async {
  for (final tab in ['home', 'activity', 'shared', 'money']) {
    await tapAndSettle(t, find.byKey(Key('tab-$tab')));
    await check();
  }
  await tapAndSettle(t, find.byKey(const Key('add')));
  await check();
  await t.pageBack();
  await t.pumpAndSettle();
  await tapAndSettle(t, find.byKey(const Key('tab-home')));
  await tapAndSettle(t, find.byKey(const Key('settings')));
  await check();
  for (final page in ['Security', 'Reminders', 'Export and backup']) {
    // Rows below the fold are not built until scrolled to.
    await t.scrollUntilVisible(
      find.text(page),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapAndSettle(t, find.text(page));
    await check();
    await t.pageBack();
    await t.pumpAndSettle();
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('POL-1 guidelines, ${brightness.name}', (t) async {
      final semantics = t.ensureSemantics();
      t.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await (await sample()).start(t);
      await tour(t, () async {
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
      });
      semantics.dispose();
    });
  }

  testWidgets('POL-2 double size text', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await (await sample()).start(t);
    // An overflow is reported as a test error.
    await tour(t, () async {});
  });

  testWidgets('POL-3 the lock hides messages and returns at once', (t) async {
    final h = await sample();
    await h.deps.lock.setPin('111111');
    await h.ledger.setSetting('lock.after', '0');
    await h.start(t);
    await typeKeys(t, '111111');
    await tapAndSettle(t, find.byKey(const Key('add')));
    await typeKeys(t, '5');
    await tapAndSettle(t, find.byKey(const Key('save')));
    expect(find.textContaining('Saved'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.textContaining('Saved'), findsNothing);
  });

  test('POL-4 transfers and repayments are not imported twice', () async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final a = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: Money.zero,
    );
    final b = await h.ledger.addAccount(
      name: 'Cash',
      type: AccountType.cash,
      opening: Money.zero,
    );
    final p = await h.ledger.addPerson('Dev');
    await h.ledger.addTxn(TxnDraft.transfer(const Money(200), a, b));
    await h.ledger.settle(p, const Money(300), accountId: a);
    ImportRow row(int minor, {required bool income}) => ImportRow(
      day: testNow,
      amount: Money(minor),
      title: 'x',
      income: income,
    );
    final done = await importRows(h.ledger, [
      row(200, income: false),
      row(300, income: true),
    ], accountId: a);
    expect(done.ids, isEmpty);
    expect(done.duplicates, 2);
    await h.db.close();
  });

  test('POL-5 your own expense needs an account', () async {
    final h = Harness();
    expect(
      () => h.ledger.addTxn(TxnDraft.expense(const Money(1), '')),
      throwsArgumentError,
    );
    await h.db.close();
  });
}
