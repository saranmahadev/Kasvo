import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/awards.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../domain/awards.dart';
import '../domain/day.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';
import 'medal.dart';

/// One earned award, celebrated.
class AwardScreen extends StatefulWidget {
  const AwardScreen({
    super.key,
    required this.deps,
    required this.award,
    required this.day,
  });

  final Deps deps;
  final Award award;
  final String day;

  @override
  State<AwardScreen> createState() => _AwardScreenState();
}

class _AwardScreenState extends State<AwardScreen> {
  @override
  void initState() {
    super.initState();
    final ledger = widget.deps.ledger;
    cues.rewardOnce(ledger, 'award.${widget.award.id}');
    ledger.seeAward(widget.award.id);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.award;
    final t = context.tokens;
    return SubPage(
      title: '',
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BigButton(
            tr('Show on my card'),
            key: const Key('show-on-card'),
            onPressed: () async {
              final navigator = Navigator.of(context);
              await widget.deps.ledger.setSetting('awards.shown', a.id);
              navigator.pop();
            },
          ),
          const SizedBox(height: 8),
          BigButton(
            tr('Done'),
            quiet: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      children: [
        const SizedBox(height: 24),
        Center(child: Medal(a, earned: true, size: 140)),
        const SizedBox(height: 24),
        Text(
          tr(a.name),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(tr(a.detail), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          trf('Earned {date}', {
            'date': '${shortDay(widget.day)} ${parseDay(widget.day).year}',
          }),
          textAlign: TextAlign.center,
          style: TextStyle(color: t.inkMuted),
        ),
      ],
    );
  }
}
