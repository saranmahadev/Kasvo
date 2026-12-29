import 'package:material_ui/material_ui.dart';

import '../app/deps.dart';
import '../data/profile.dart';
import '../design/widgets.dart';
import '../feedback/cues.dart';
import '../l10n/tr.dart';
import 'background.dart';

/// All thirty-six, by set; a tap chooses.
class BackgroundsScreen extends StatelessWidget {
  const BackgroundsScreen({super.key, required this.deps});

  final Deps deps;

  @override
  Widget build(BuildContext context) => Watch<(Profile, List<Background>)>(
    on: deps.ledger,
    load: () async => (await deps.ledger.profile(), await loadBackgrounds()),
    builder: (context, data) {
      final (me, all) = data;
      final groups = {for (final b in all) b.group};
      return SubPage(
        title: tr('Card background'),
        children: [
          for (final group in groups) ...[
            SectionLabel(tr(group)),
            GridView.count(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: cardSize.aspectRatio,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final b in all.where((b) => b.group == group))
                  _Swatch(deps: deps, background: b, chosen: me.background),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.deps,
    required this.background,
    required this.chosen,
  });

  final Deps deps;
  final Background background;
  final String chosen;

  @override
  Widget build(BuildContext context) {
    final on = background.id == chosen;
    return Semantics(
      button: true,
      selected: on,
      label: tr(background.name),
      child: InkWell(
        key: Key('background-${background.id}'),
        onTap: () {
          cues.play(Cue.tick);
          deps.ledger.setSetting('profile.background', background.id);
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: CustomPaint(
            painter: BackgroundPainter(background),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        tr(background.name),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: background.ink,
                        ),
                      ),
                    ),
                  ),
                  if (on) Icon(Icons.check_circle, color: background.ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
