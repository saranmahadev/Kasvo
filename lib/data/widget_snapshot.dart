import '../app/deps.dart';
import '../l10n/tr.dart';
import 'budgets.dart';
import 'ledger.dart';
import 'plan.dart';

const _hidden = '••••';

/// What the home screen widgets may show. Nothing private is written unless
/// the person asked for it.
Future<Map<String, String>> widgetSnapshot(Deps deps) async {
  final ledger = deps.ledger;
  final show =
      !deps.hideAmounts && await ledger.setting('widget.amounts') == 'yes';
  final currency = await ledger.setting('currency') ?? 'INR';
  final out = {
    'day': ledger.today,
    'today.title': tr('Left today'),
    'today.value': _hidden,
    'today.note': tr('Open Kasvo to see'),
    'budget.title': tr('Budget'),
    'budget.value': _hidden,
    'budget.note': tr('Open Kasvo to see'),
    'bill.title': tr('Next bill'),
    'bill.value': _hidden,
    'bill.note': tr('Open Kasvo to see'),
  };
  if (!show) return out;
  final plan = await ledger.plan();
  out['today.value'] = plan.result.leftToday.format(currency: currency);
  out['today.note'] = trf('{amount} spent today', {
    'amount': (await ledger.spent(
      ledger.today,
      ledger.today,
    )).format(currency: currency),
  });
  final budgets = await ledger.budgets()
    ..sort((a, b) => b.percent.compareTo(a.percent));
  final budget = budgets.firstOrNull;
  out['budget.value'] = budget == null ? '—' : '${budget.percent}%';
  out['budget.note'] = budget == null ? tr('No budget yet') : budget.name;
  final bill = (await ledger.bills()).firstOrNull;
  out['bill.value'] = bill == null
      ? '—'
      : bill.amount.format(currency: currency);
  out['bill.note'] = bill == null
      ? tr('Nothing due')
      : '${bill.name} · ${bill.due.substring(5)}';
  return out;
}
