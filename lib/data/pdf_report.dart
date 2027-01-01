import '../domain/day.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';
import 'ledger.dart';
import 'organise.dart';
import 'reports.dart';

/// The report as lines for the phone to draw.
Future<List<Map<String, Object?>>> pdfBlocks(
  Ledger ledger, {
  required String from,
  required String to,
  required String Function(Money) money,
  bool entries = false,
  bool receipts = false,
}) async {
  Map<String, Object?> line(String style, String a, [String b = '']) => {
    'style': style,
    'a': a,
    'b': b,
  };
  final flow = await ledger.flow(from, to);
  final out = [
    line('title', tr('Kasvo')),
    line(
      'note',
      '${shortDay(from)} ${parseDay(from).year} – '
          '${shortDay(to)} ${parseDay(to).year}',
    ),
    line('row', tr('Came in'), money(flow.came)),
    line('row', tr('Spent'), money(flow.spent)),
    line('row', tr('Loans repaid'), money(flow.repaid)),
    line('row', tr('Saved to goals'), money(flow.saved)),
    line('heading', tr('Spending by category')),
    for (final (name, amount) in (await ledger.breakdown(
      from,
      to,
      GroupBy.category,
    )).lines)
      line('row', name, money(amount)),
  ];
  if (entries || receipts) {
    out.add(line('heading', tr('Entries')));
    for (final t in (await ledger.txns(from: from, to: to)).reversed) {
      final photo = receipts ? await ledger.receipt(t.id) : null;
      if (entries || photo != null) {
        out.add(line('row', '${shortDay(t.day)}  ${t.label}', money(t.amount)));
      }
      if (photo != null) out.add({'style': 'image', 'bytes': photo});
    }
  }
  return out;
}
