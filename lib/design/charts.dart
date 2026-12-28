import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Upright bars with a label under each; the last is picked out. Negative
/// values are drawn as their size, in the warning colour.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.semantics,
    this.height = 120,
  });

  final List<int> values;
  final List<String> labels;
  final String semantics;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final top = values.fold(1, (m, v) => v.abs() > m ? v.abs() : m);
    return Semantics(
      label: semantics,
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, v) in values.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: height * v.abs() / top + 2,
                        decoration: BoxDecoration(
                          color: v < 0
                              ? t.warn
                              : (i == values.length - 1 ? t.accent : t.link),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (labels[i].isNotEmpty)
                        Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(fontSize: 11, color: t.inkMuted),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
