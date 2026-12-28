import '../feedback/cues.dart';

import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/organise.dart';
import '../design/widgets.dart';
import '../domain/money.dart';
import '../l10n/tr.dart';

class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key, required this.deps});

  final Deps deps;

  Future<(List<TemplateRow>, Map<String, String?>)> _load() async => (
    await deps.ledger.templates(),
    {for (final a in await deps.ledger.accounts()) a.id: a.currency},
  );

  @override
  Widget build(BuildContext context) =>
      Watch<(List<TemplateRow>, Map<String, String?>)>(
        on: deps.ledger,
        load: _load,
        builder: (context, data) {
          final (templates, currencies) = data;
          return SubPage(
            title: tr('Templates'),
            children: [
              Text(
                tr(
                  templates.isEmpty
                      ? tr('Open an expense and choose “Make template”.')
                      : tr('Tap Add to record one for today.'),
                ),
              ),
              const SizedBox(height: 12),
              if (templates.isNotEmpty)
                Panel(
                  children: [
                    for (final t in templates)
                      ListTile(
                        title: Text(t.name),
                        subtitle: Text(
                          deps.money(Money(t.amount), currencies[t.accountId]),
                        ),
                        onLongPress: () {
                          cues.play(Cue.weighty);
                          deps.ledger.removeTemplate(t.id);
                        },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: tr('Remove'),
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () {
                                cues.play(Cue.weighty);
                                deps.ledger.removeTemplate(t.id);
                              },
                            ),
                            FilledButton.tonal(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final id = await deps.ledger.useTemplate(t.id);
                                cues.play(Cue.saved);
                                say(
                                  messenger,
                                  trf('Added {name}', {'name': t.name}),
                                  undo: () => deps.ledger.deleteTxn(id),
                                );
                              },
                              child: Text(tr('Add')),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          );
        },
      );
}
