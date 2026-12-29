import 'dart:math';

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

/// A ring split by share, with [centre] inside it.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.values,
    required this.colours,
    required this.semantics,
    required this.centre,
    this.size = 180,
  });

  final List<int> values;
  final List<Color> colours;
  final String semantics;
  final Widget centre;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semantics,
    child: ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _Ring(values, colours),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: FittedBox(fit: BoxFit.scaleDown, child: centre),
          ),
        ),
      ),
    ),
  );
}

class _Ring extends CustomPainter {
  const _Ring(this.values, this.colours);

  final List<int> values;
  final List<Color> colours;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold(0, (s, v) => s + max(0, v));
    if (total == 0) return;
    final box = (Offset.zero & size).deflate(11);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22;
    var from = -pi / 2;
    for (final (i, v) in values.indexed) {
      final sweep = 2 * pi * max(0, v) / total;
      // A small gap tells neighbours apart without relying on colour.
      final gap = values.length > 1 && sweep > 0.04 ? 0.025 : 0.0;
      canvas.drawArc(box, from, sweep - gap, false, paint..color = colours[i]);
      from += sweep;
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.values.toString() != values.toString() ||
      old.colours.toString() != colours.toString();
}

/// A line over time, with the first and last labels under it.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.values,
    required this.labels,
    required this.semantics,
    this.height = 140,
  });

  final List<int> values;
  final List<String> labels;
  final String semantics;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final style = TextStyle(fontSize: 11, color: t.inkMuted);
    return Semantics(
      label: semantics,
      child: ExcludeSemantics(
        child: Column(
          children: [
            SizedBox(
              height: height,
              width: double.infinity,
              child: CustomPaint(painter: _Line(values, t.link, t.hairline)),
            ),
            const SizedBox(height: 4),
            if (labels.length <= 6)
              Row(
                children: [
                  for (final l in labels)
                    Expanded(
                      child: Text(
                        l,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        textAlign: TextAlign.center,
                        style: style,
                      ),
                    ),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(labels.first, style: style),
                  Text(labels.last, style: style),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Line extends CustomPainter {
  const _Line(this.values, this.colour, this.base);

  final List<int> values;
  final Color colour, base;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final top = values.fold(1, max);
    final step = size.width / values.length;
    final points = [
      for (final (i, v) in values.indexed)
        Offset(step * (i + 0.5), 6 + (size.height - 12) * (1 - v / top)),
    ];
    canvas.drawLine(
      Offset(0, size.height - 6),
      Offset(size.width, size.height - 6),
      Paint()..color = base,
    );
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = colour,
    );
    if (points.length <= 24) {
      for (final p in points) {
        canvas.drawCircle(p, 4, Paint()..color = colour);
      }
    }
  }

  @override
  bool shouldRepaint(_Line old) =>
      old.values.toString() != values.toString() || old.colour != colour;
}
