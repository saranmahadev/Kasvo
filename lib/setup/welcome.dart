import 'package:material_ui/material_ui.dart';

import '../design/logo.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/tr.dart';

/// Three ways in, each plainly a button.
class Welcome extends StatelessWidget {
  const Welcome({
    super.key,
    required this.languages,
    required this.onNew,
    required this.onBack,
    required this.onSample,
  });

  final Widget languages;
  final VoidCallback onNew, onBack, onSample;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      body: Readable(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Center(child: Logo(size: 88)),
              const SizedBox(height: 16),
              Text(
                tr('Welcome to Kasvo'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tr('Know what is really yours to spend.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: t.inkMuted),
              ),
              const SizedBox(height: 24),
              _Door(
                key: const Key('door-new'),
                title: tr('I’m new here'),
                note: tr('Set up my money in a few steps'),
                icon: Icons.arrow_forward,
                fill: t.action,
                ink: t.onAction,
                border: t.action,
                onTap: onNew,
              ),
              const SizedBox(height: 12),
              _Door(
                key: const Key('door-back'),
                title: tr('I’m back'),
                note: tr('Restore from my backup file'),
                icon: Icons.restore,
                fill: t.surface,
                ink: t.ink,
                border: t.action,
                onTap: onBack,
              ),
              const SizedBox(height: 12),
              CustomPaint(
                foregroundPainter: _Dashes(t.warn),
                child: _Door(
                  key: const Key('door-sample'),
                  title: tr('Explore with sample data'),
                  note: tr('Look around first. Clear it any time.'),
                  icon: Icons.visibility_outlined,
                  fill: t.categories[3].$2,
                  ink: t.ink,
                  border: null,
                  onTap: onSample,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                tr('Everything stays on this phone'),
                textAlign: TextAlign.center,
                style: TextStyle(color: t.inkMuted),
              ),
              const SizedBox(height: 16),
              Center(child: languages),
            ],
          ),
        ),
      ),
    );
  }
}

class _Door extends StatelessWidget {
  const _Door({
    super.key,
    required this.title,
    required this.note,
    required this.icon,
    required this.fill,
    required this.ink,
    required this.border,
    required this.onTap,
  });

  final String title, note;
  final IconData icon;
  final Color fill, ink;
  final Color? border;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: border == null
            ? BorderSide.none
            : BorderSide(color: border!, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        enableFeedback: false,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    Text(note, style: TextStyle(color: ink)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(icon, color: ink),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A dashed outline: this one is for trying, not for keeps.
class _Dashes extends CustomPainter {
  const _Dashes(this.colour);

  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(18),
        ),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = colour;
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 12) {
        canvas.drawPath(metric.extractPath(at, at + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.colour != colour;
}
