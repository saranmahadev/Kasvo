import 'package:material_ui/material_ui.dart';

import '../l10n/tr.dart';
import 'tokens.dart';

/// The K mark on its white tile, as on the launcher icon.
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
    // Drawn on a 64 unit grid.
    canvas.scale(size.width / 64);
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, 64, 64, const Radius.circular(18)),
      Paint()..color = logoPaper,
    );
    Paint stroke(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(const Offset(20, 15), const Offset(20, 49), stroke(logoInk))
      ..drawPath(
        Path()
          ..moveTo(20, 35)
          ..cubicTo(28, 33, 38, 27, 45, 17),
        stroke(logoAccent),
      )
      ..drawLine(const Offset(29, 33), const Offset(45, 49), stroke(logoInk));
  }

  @override
  bool shouldRepaint(_Mark old) => false;
}
