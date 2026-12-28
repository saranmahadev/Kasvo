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
}
