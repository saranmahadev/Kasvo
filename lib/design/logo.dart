import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import 'tokens.dart';

/// Three rising dots on their pane of glass, as on the launcher icon.
class Logo extends StatelessWidget {
  const Logo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('Kasvo logo'),
    child: CustomPaint(size: Size.square(size), painter: const _Mark()),
  );
}

class _Mark extends CustomPainter {
  const _Mark();

  @override
  void paint(Canvas canvas, Size size) {
    // The same 512 unit square as tool/make_icon.dart.
    canvas.scale(size.width / 512);
    final tile = RRect.fromLTRBR(0, 0, 512, 512, const Radius.circular(118));
    canvas
      ..clipRRect(tile)
      ..drawRRect(tile, Paint()..color = logoPaper);
    const places = [(118.0, 124.0, 235.0), (440.0, 300.0, 205.0)];
    for (final (i, (x, y, r)) in [...places, (150.0, 468.0, 195.0)].indexed) {
      final (inner, outer) = logoOrbs[i];
      final area = Rect.fromCircle(center: Offset(x, y), radius: r);
      canvas.drawCircle(
        area.center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              inner.withValues(alpha: 0.9),
              outer.withValues(alpha: 0.75),
              outer.withValues(alpha: 0),
            ],
            stops: const [0, 0.6, 1],
          ).createShader(area),
      );
    }
    const centre = Offset(256, 256);
    canvas
      ..drawCircle(
        centre.translate(0, 14),
        160,
        Paint()
          ..color = logoShadow.withValues(alpha: 0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
      )
      ..drawCircle(centre, 160, Paint()..color = logoGlass)
      ..drawCircle(
        centre,
        160,
        Paint()
          ..color = logoEdge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    // Growth: three rising dots, smallest first.
    canvas
      ..drawCircle(const Offset(176, 316), 24, Paint()..color = logoInk)
      ..drawCircle(const Offset(232, 268), 30, Paint()..color = logoMid)
      ..drawCircle(const Offset(316, 208), 52, Paint()..color = logoAccent);
  }

  @override
  bool shouldRepaint(_Mark old) => false;
}
