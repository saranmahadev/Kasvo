import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import '../activity/txn_row.dart';
import '../app/deps.dart';
import '../data/insights.dart';
import '../design/icons.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/day.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.deps});

  final Deps deps;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  /// A month a few days old says little, so it opens on the one before.
  late DateTime _month = () {
    final now = widget.deps.ledger.clock();
    return now.day <= 5 ? DateTime(now.year, now.month - 1) : now;
  }();

  void _step(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final deps = widget.deps;
    return SubPage(
      title: monthLabel(_month),
      actions: [
        IconButton(
          tooltip: tr('Previous month'),
          onPressed: () => _step(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        IconButton(
          tooltip: tr('Next month'),
          onPressed: () => _step(1),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
      children: [
        Watch<Review>(
          on: deps.ledger,
          load: () => deps.ledger.review(_month),
          builder: (context, r) {
            final change = r.total - r.before;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Figure(
                  caption: tr('Spent'),
                  value: deps.money(r.total),
                  note: r.before.minor == 0
                      ? null
                      : change.isNegative
                      ? trf('{money} less than the month before', {
                          'money': deps.money(-change),
                        })
                      : trf('{money} more than the month before', {
                          'money': deps.money(change),
                        }),
                ),
                SectionLabel(tr('By category')),
                if (r.categories.isEmpty)
                  Text(tr('Nothing to compare yet'))
                else
                  Panel(
                    children: [
                      for (final c in r.categories) ...[
                        ItemRow(
                          title: c.name,
                          icon: categoryIcon(c.icon),
                          subtitle: [
                            trf('Before {money}', {
                              'money': deps.money(c.before),
                            }),
                            if (c.limit != null)
                              trf('budget {money}', {
                                'money': deps.money(c.limit!),
                              }),
                          ].join(' · '),
                          value: deps.money(c.spent),
                        ),
                        if (c.limit != null)
                          LinearProgressIndicator(
                            value: (c.spent.minor / c.limit!.minor).clamp(0, 1),
                            color: c.spent.compareTo(c.limit!) > 0
                                ? context.tokens.warn
                                : context.tokens.accent,
                          ),
                      ],
                    ],
                  ),
                if (r.regrets.isNotEmpty) ...[
                  SectionLabel(tr('Not worth it')),
                  Panel(
                    children: [
                      for (final t in r.regrets)
                        TxnTile(deps, t, showDay: true),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}
