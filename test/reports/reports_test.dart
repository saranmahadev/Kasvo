import 'package:flutter_test/flutter_test.dart';
import 'package:kasvo/data/ledger.dart';
import 'package:kasvo/data/organise.dart';
import 'package:kasvo/data/reports.dart';
import 'package:kasvo/domain/money.dart';
import 'package:material_ui/material_ui.dart';

import '../support/harness.dart';

Future<(Harness, String)> set() async {
  final h = Harness();
  await h.ledger.seedDefaults();
  final bank = await h.ledger.addAccount(
    name: 'Bank',
    type: AccountType.bank,
    opening: const Money(10000000),
  );
  final food = (await h.ledger.categories()).first.id;
  final trip = await h.ledger.addTag('trip');
  final p = await h.ledger.addPerson('Dev');
  await h.ledger.addTxn(
    TxnDraft.expense(
      const Money(100000),
      bank,
      categoryId: food,
      place: 'Olive',
      tags: [trip],
      shares: {p: const Money(40000)},
    ),
  );
  await h.ledger.addTxn(
    TxnDraft.expense(const Money(25000), bank, at: DateTime(2025, 12, 3)),
  );
  await h.ledger.addTxn(TxnDraft.income(const Money(500000), bank));
  return (h, bank);
}

void main() {
  test('RPT-1 RPT-2 groupings agree with the total', () async {
    final (h, _) = await set();
    for (final by in GroupBy.values) {
      final r = await h.ledger.breakdown('2026-01-01', '2026-01-31', by);
      expect(r.total, const Money(60000), reason: by.name);
      if (by != GroupBy.tag) {
        expect(
          r.lines.fold(Money.zero, (s, l) => s + l.$2),
          r.total,
          reason: by.name,
        );
      }
    }
    final place = await h.ledger.breakdown(
      '2026-01-01',
      '2026-01-31',
      GroupBy.place,
    );
    expect(place.lines.single, ('Olive', const Money(60000)));
    await h.db.close();
  });

  test('RPT-3 RPT-4 RPT-5 months, flow and days', () async {
    final (h, _) = await set();
    final months = await h.ledger.monthlySpend(6);
    expect(months.map((m) => m.$2.minor).toList(), [0, 0, 0, 0, 25000, 60000]);
    final flow = await h.ledger.flow('2026-01-01', '2026-01-31');
    expect(
      (flow.came, flow.spent, flow.left),
      (const Money(500000), const Money(60000), const Money(440000)),
    );
    final days = await h.ledger.days(DateTime(2026, 1));
    expect(days[12]!.$1, const Money(500000));
    expect(days[12]!.$2, const Money(60000));
    await h.db.close();
  });

  testWidgets('RPT-6 screens and the PDF', (t) async {
    final (h, _) = await set();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-activity')));
    await tapAndSettle(t, find.byKey(const Key('reports')));
    expect(find.text('Food'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('choice-Place')));
    expect(find.text('Olive'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('pdf')));
    expect(find.textContaining('not encrypted'), findsOneWidget);
    await tapAndSettle(t, find.byKey(const Key('save-pdf')));
    expect(h.device.saved.keys.single, 'kasvo-2026-01.pdf');
    expect(
      h.device.pdf.any((b) => b['a'] == 'Food' && b['b'] == '₹600'),
      isTrue,
    );
  });

  test('RPT-7 RPT-8 a page for each line adds up', () async {
    final (h, bank) = await set();
    final food = (await h.ledger.categories()).first.id;
    final snacks = await h.ledger.addCategory('Snacks', icon: 'food');
    await h.ledger.setParent(snacks, food);
    await h.ledger.addTxn(
      TxnDraft.expense(
        const Money(5000),
        bank,
        categoryId: snacks,
        place: 'Olive',
      ),
    );
    for (final by in [
      GroupBy.category,
      GroupBy.account,
      GroupBy.tag,
      GroupBy.place,
    ]) {
      final report = await h.ledger.breakdown('2026-01-01', '2026-01-31', by);
      for (final (name, amount) in report.lines) {
        final d = await h.ledger.detail(
          by,
          name,
          from: '2026-01-01',
          to: '2026-01-31',
          beforeFrom: '2025-12-01',
          beforeTo: '2025-12-31',
        );
        expect(d.total, amount, reason: '${by.name} $name');
        expect(d.months, hasLength(6));
        expect(d.months.last.$2, amount);
        for (final sum in [
          d.parts.fold(Money.zero, (s, p) => s + p.$2),
          d.places.fold(Money.zero, (s, p) => s + p.$2),
        ]) {
          expect(sum, amount, reason: '${by.name} $name');
        }
        expect(d.biggest, isNotEmpty);
      }
    }
    await h.db.close();
  });

  test('RPT-3 changes and months recorded', () async {
    final (h, _) = await set();
    expect(await h.ledger.monthsRecorded(), 2);
    final changes = await h.ledger.changes();
    expect(changes.first.$1, 'Food');
    expect(changes.first.$2, const Money(60000));
    await h.db.close();
  });

  testWidgets('RPT-7 RPT-9 RPT-10 from Activity to each page', (t) async {
    final (h, _) = await set();
    await h.start(t);
    await tapAndSettle(t, find.byKey(const Key('tab-activity')));
    await tapAndSettle(t, find.byKey(const Key('calendar')));
    await t.pageBack();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('trends')));
    expect(find.text('Changed most'), findsOneWidget);
    await tapAndSettle(t, find.text('3 months'));
    expect(find.bySemanticsLabel(RegExp('Jan: ₹600')), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tapAndSettle(t, find.byKey(const Key('reports')));
    expect(find.text('Trends and money flow'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Food 100%')), findsOneWidget);
    await tapAndSettle(t, find.text('Food'));
    expect(find.text('Six months'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Olive'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await h.db.close();
  });
}
