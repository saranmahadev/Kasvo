import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/domain/money.dart';
import 'package:kasvo/domain/reminders.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<void> enter(WidgetTester t, String key, String text) async {
  final f = find.descendant(
    of: find.byKey(Key(key)),
    matching: find.byType(TextField),
  );
  await t.ensureVisible(f);
  await t.enterText(f, text);
  await t.pumpAndSettle();
}

Future<Harness> setup(WidgetTester t) async {
  final h = Harness();
  await h.start(t, setUp: false);
  await tapAndSettle(t, find.text('Skip intro'));
  await tapAndSettle(t, find.text('Set up my money'));
  await tapAndSettle(t, find.text('Continue'));
  return h;
}

Future<void> waitOut(WidgetTester t) async {
  await t.pump(const Duration(seconds: 6));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('STAB-14 going back does not create accounts twice', (t) async {
    final h = await setup(t);
    await enter(t, 'balance-Bank', '1000');
    await tapAndSettle(t, find.text('Continue'));
    await tapAndSettle(t, find.byKey(const Key('setup-back')));
    await enter(t, 'balance-Bank', '2500');
    await tapAndSettle(t, find.text('Continue'));
    final accounts = await h.ledger.accounts();
    expect(accounts.single.balance, const Money(250000));
  });

  testWidgets('STAB-14 the phone back button goes to the step before', (
    t,
  ) async {
    await setup(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('When does money come in?'), findsOneWidget);
  });

  testWidgets('STAB-15 typed amounts are read or refused, never dropped', (
    t,
  ) async {
    final h = await setup(t);
    await enter(t, 'balance-Bank', 'about 500');
    await enter(t, 'balance-Cash', '500');
    await tapAndSettle(t, find.text('Continue'));
    expect(find.text('Check the amount for Bank'), findsOneWidget);
    expect(await h.ledger.accounts(), isEmpty);
    await waitOut(t);
    await enter(t, 'balance-Bank', '₹25,000/-');
    await enter(t, 'balance-Cash', 'Rs. 500');
    await tapAndSettle(t, find.text('Continue'));
    expect(
      [for (final a in await h.ledger.accounts()) a.balance.minor],
      [2500000, 50000],
    );
  });

  testWidgets('STAB-20 a bill asks for its day', (t) async {
    final h = await setup(t);
    await enter(t, 'balance-Bank', '1000');
    await tapAndSettle(t, find.text('Continue'));
    await enter(t, 'bill-Rent', '8000');
    await tapAndSettle(t, find.text('Continue'));
    expect(find.text('Which day of the month is Rent due?'), findsOneWidget);
    expect(await h.ledger.bills(), isEmpty);
  });

  testWidgets('STAB-16 kept aside is named, and releasing asks', (t) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await h.ledger.addSetAside('Kept aside', const Money(50000));
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-money')));
    await t.scrollUntilVisible(
      find.text('Goals'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tapAndSettle(t, find.text('Goals'));
    await tapAndSettle(t, find.text('Kept aside'));
    await tapAndSettle(t, find.text('Kept aside'));
    expect(await h.ledger.setAsides(), hasLength(1));
    await tapAndSettle(t, find.byKey(const Key('confirm')));
    expect(await h.ledger.setAsides(), isEmpty);
  });

  testWidgets('STAB-17 nothing entered yet is not overspending', (t) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    final bank = await h.ledger.addAccount(
      name: 'Bank',
      type: AccountType.bank,
      opening: Money.zero,
    );
    await h.ledger.addTxn(TxnDraft.expense(const Money(4000), bank));
    await h.start(t);
    expect(find.text('Over today by'), findsNothing);
    expect(find.byKey(const Key('add-money')), findsOneWidget);
  });

  for (final (name, inset) in [('closed', 0.0), ('open', 300.0)]) {
    testWidgets('STAB-18 small phone with the keyboard $name', (t) async {
      final h = Harness();
      await h.ledger.seedDefaults();
      await h.ledger.addAccount(
        name: 'Bank',
        type: AccountType.bank,
        opening: Money.zero,
      );
      await h.start(t);
      t.view.physicalSize = const Size(1080, 1920);
      t.view.viewInsets = FakeViewPadding(bottom: inset * 3);
      await t.pumpAndSettle();
      await tapAndSettle(t, find.byKey(const Key('add')));
      expect(t.takeException(), isNull);
      for (final f in [
        find.byKey(const Key('total')),
        find.byKey(const Key('save')),
        if (inset == 0) find.text('Bank'),
      ]) {
        expect(f.hitTestable(), findsOneWidget);
      }
    });
  }

  testWidgets('STAB-19 titles and tabs fit with large text', (t) async {
    final h = Harness();
    await h.ledger.seedDefaults();
    await h.start(t);
    await h.deps.setLanguage('ta');
    t.view.physicalSize = const Size(1080, 1920);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    for (final id in ['home', 'activity', 'shared', 'money']) {
      final label = find.descendant(
        of: find.byKey(Key('tab-$id')),
        matching: find.byType(Text),
      );
      expect(
        find.ancestor(of: label, matching: find.byType(FittedBox)),
        findsOneWidget,
      );
    }
    await h.deps.setLanguage('en');
    await t.pumpAndSettle();
  });

  testWidgets('STAB-21 early in a month, the review shows the last one', (
    t,
  ) async {
    final h = Harness(now: DateTime(2026, 2, 1, 10));
    await h.ledger.seedDefaults();
    await h.start(t);
    await tapAndSettle(t, find.text('Month review'));
    expect(find.text('January 2026'), findsOneWidget);
    expect(find.textContaining('than the month before'), findsNothing);
  });

  test('STAB-24 check-ins run for two months', () {
    final plan = reminderPlan(
      now: DateTime(2026, 1, 12, 14),
      loggedToday: false,
      billDays: const [],
      checkIn: 21 * 60,
    );
    expect(plan.last.at.difference(DateTime(2026, 1, 12)).inDays, 59);
    expect(plan.every((r) => r.id < 200), isTrue);
  });
}
