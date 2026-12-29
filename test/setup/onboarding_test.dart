import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/app/bootstrap.dart';
import 'package:kasvo/data/plan.dart';
import 'package:kasvo/data/profile.dart';
import 'package:kasvo/domain/money.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

void main() {
  testWidgets('SET-1 SET-2 intro, then set up', (t) async {
    final h = Harness();
    await h.start(t, setUp: false);
    expect(find.text('Count your share, not the whole bill'), findsOneWidget);
    await tapAndSettle(t, find.text('Skip intro'));
    await tapAndSettle(t, find.text('I’m new here'));
    // The name can wait.
    await tapAndSettle(t, find.text('Skip for now'));
    await tapAndSettle(t, find.byKey(const Key('choice-USD')));
    await tapAndSettle(t, find.text('Continue'));
    await t.enterText(find.byKey(const Key('balance-Bank')), '1000');
    await tapAndSettle(t, find.text('Continue'));
    await t.enterText(find.byKey(const Key('bill-Rent')), '300');
    await t.enterText(find.byKey(const Key('day-Rent')), '5');
    await tapAndSettle(t, find.text('Continue'));
    await tapAndSettle(t, find.text('Skip for now'));
    // Habits, then the first backup.
    await tapAndSettle(t, find.text('Continue'));
    await tapAndSettle(t, find.text('Skip for now'));
    expect(find.text('You’re ready'), findsOneWidget);
    await tapAndSettle(t, find.text('Go to Home'));
    expect(find.byKey(const Key('screen-home')), findsOneWidget);
    expect(h.deps.currency, 'USD');
    expect((await h.ledger.accounts()).single.balance, const Money(100000));
    expect((await h.ledger.bills()).single.amount, const Money(30000));
  });

  testWidgets('SET-3 resumes at the step it was left on', (t) async {
    final h = Harness();
    await h.ledger.setSetting('setup.step', 'bills');
    await h.start(t, setUp: false);
    expect(find.text('Which bills repeat?'), findsOneWidget);
    await tapAndSettle(t, find.text('Skip for now'));
    expect(find.text('Protect Kasvo'), findsOneWidget);
  });

  testWidgets('SET-4 sample data can be explored and erased', (t) async {
    final h = Harness();
    await h.start(t, setUp: false);
    await tapAndSettle(t, find.text('Skip intro'));
    await tapAndSettle(t, find.text('Explore with sample data'));
    expect(await h.ledger.txns(), isNotEmpty);
    await tapAndSettle(t, find.text('Start with my own money'));
    await tapAndSettle(t, find.text('Erase'));
    expect(await h.ledger.txns(), isEmpty);
    expect(await h.ledger.accounts(), isEmpty);
    expect(find.text('Welcome to Kasvo'), findsOneWidget);
  });

  testWidgets('SET-5 loading, then an error if the data will not open', (
    t,
  ) async {
    await t.pumpWidget(Bootstrap(open: () async => throw StateError('bad')));
    expect(find.text('Unlocking your data…'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('Kasvo could not open your data'), findsOneWidget);
  });

  testWidgets('SET-10 SET-11 three doors, and a name to start', (t) async {
    final h = Harness();
    await h.start(t, setUp: false);
    await tapAndSettle(t, find.text('Skip intro'));
    expect(find.widgetWithText(FilledButton, 'I’m new here'), findsNothing);
    expect(find.byKey(const Key('door-new')), findsOneWidget);
    expect(find.byKey(const Key('door-back')), findsOneWidget);
    expect(find.byKey(const Key('door-sample')), findsOneWidget);

    await tapAndSettle(t, find.byKey(const Key('door-back')));
    await t.pageBack();
    await t.pumpAndSettle();

    await tapAndSettle(t, find.byKey(const Key('door-new')));
    expect(find.text('What should we call you?'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('setup-back')));
    expect(find.text('Welcome to Kasvo'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('door-new')));
    await t.enterText(find.byKey(const Key('name')), 'Saran');
    await tapAndSettle(t, find.text('Continue'));
    expect((await h.ledger.profile()).name, 'Saran');
    await tapAndSettle(t, find.byKey(const Key('setup-back')));
    expect(find.text('Saran'), findsOneWidget);
    await h.db.close();
  });

  testWidgets('SET-12 from sample data to your own money', (t) async {
    final h = Harness();
    await h.start(t, setUp: false);
    await tapAndSettle(t, find.text('Skip intro'));
    await tapAndSettle(t, find.byKey(const Key('door-sample')));
    await tapAndSettle(t, find.text('Start with my own money'));
    await tapAndSettle(t, find.text('Erase'));
    expect(find.text('Welcome to Kasvo'), findsOneWidget);
    expect(await h.ledger.accounts(), isEmpty);
    await h.db.close();
  });
}
