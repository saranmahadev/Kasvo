import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/domain/money.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<Harness> at(WidgetTester t, Size size) async {
  final h = Harness();
  await h.start(t);
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(5000000),
  );
  await h.ledger.addTxn(TxnDraft.expense(const Money(64000), bank));
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  await t.pumpAndSettle();
  return h;
}

Future<void> walk(WidgetTester t) async {
  for (final tab in ['activity', 'shared', 'money', 'home']) {
    await tapAndSettle(t, find.byKey(Key('tab-$tab')));
  }
  await tapAndSettle(t, find.byKey(const Key('add')));
  await typeKeys(t, '5');
  Navigator.of(t.element(find.byKey(const Key('save')))).pop();
  await t.pumpAndSettle();
  await tapAndSettle(t, find.byKey(const Key('settings')));
}

void main() {
  testWidgets('WIDE-1 WIDE-2 WIDE-3 a large tablet', (t) async {
    await at(t, const Size(1280, 800));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byKey(const Key('screen-activity')), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('settings')));
    expect(
      t.getSize(find.byType(ListView).last).width,
      lessThanOrEqualTo(640),
    );
  });

  testWidgets('WIDE-1 WIDE-3 a phone keeps the bottom bar', (t) async {
    await at(t, const Size(390, 844));
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byKey(const Key('screen-activity')), findsNothing);
  });

  for (final (name, size) in [
    ('1024 tablet', Size(1024, 768)),
    ('narrow foldable', Size(320, 720)),
    ('phone on its side', Size(844, 390)),
  ]) {
    testWidgets('WIDE-4 $name', (t) async {
      await at(t, size);
      await walk(t);
    });
  }
}
