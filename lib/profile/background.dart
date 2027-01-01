import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One card background: artwork drawn on a 340 by 200 card.
class Background {
  Background(
    this.id,
    this.name,
    this.group,
    this.ink,
    String svg, {
    this.veil = 0,
  }) : _svg = svg;

  /// How strongly the side with the words is shaded, where the art is busy.
  final double veil;

  final String id, name, group;

  /// The colour of words on it.
  final Color ink;
  final String _svg;

  late final _Art _art = _Art.read(_svg);
}

const cardSize = Size(340, 200);

List<Background>? _all;

/// The thirty-six designs, read once.
Future<List<Background>> loadBackgrounds() async {
  if (_all != null) return _all!;
  // Not loadString: that decodes large files on another thread.
  final bytes = await rootBundle.load('assets/backgrounds.json');
  final list = jsonDecode(utf8.decode(bytes.buffer.asUint8List())) as List;
  return _all = [
    for (final b in list.cast<Map<String, dynamic>>())
      Background(
        b['id'] as String,
        b['name'] as String,
        b['group'] as String,
        _colour(b['ink'] as String)!,
        b['svg'] as String,
        veil: (b['veil'] as num? ?? 0).toDouble(),
      ),
  ];
}

class BackgroundPainter extends CustomPainter {
  const BackgroundPainter(this.background);

  final Background background;

  @override
  void paint(Canvas canvas, Size size) {
    // Fills the space, cropping what does not fit.
    final scale = max(
      size.width / cardSize.width,
      size.height / cardSize.height,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - cardSize.width * scale) / 2,
      (size.height - cardSize.height * scale) / 2,
    );
    canvas.scale(scale);
    for (final shape in background._art.shapes) {
      shape(canvas);
    }
    if (background.veil > 0) {
      // Black under light words, white under dark ones.
      final base = background.ink.computeLuminance() > 0.5
          ? _colour('#000000')!
          : _colour('#FFFFFF')!;
      final shade = base.withValues(alpha: background.veil);
      canvas.drawRect(
        Offset.zero & cardSize,
        Paint()
          ..shader = LinearGradient(
            colors: [shade, shade, base.withValues(alpha: 0)],
            stops: const [0, 0.4, 0.95],
          ).createShader(Offset.zero & cardSize),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BackgroundPainter old) => old.background != background;
}

/// `#RRGGBB` as a colour, null for `none`.
Color? _colour(String? hex, [double opacity = 1]) {
  if (hex == null || !hex.startsWith('#')) return null;
  final rgb = int.parse(hex.substring(1), radix: 16);
  return Color(rgb | 0xFF000000).withValues(alpha: opacity);
}

/// The small part of SVG the artwork uses: a gradient, rectangles, circles,
/// ellipses and paths.
class _Art {
  _Art(this.shapes);

  final List<void Function(Canvas)> shapes;

  static final _tag = RegExp(r'<(\w+)([^>]*?)/?>');
  static final _attribute = RegExp(r'([\w-]+)="([^"]*)"');

  static _Art read(String svg) {
    final shapes = <void Function(Canvas)>[];
    final stops = <Color>[];
    var across = const Offset(1, 1);
    for (final tag in _tag.allMatches(svg)) {
      final a = {for (final m in _attribute.allMatches(tag[2]!)) m[1]!: m[2]!};
      double n(String key, [double or = 0]) =>
          double.tryParse(a[key] ?? '') ?? or;
      if (tag[1] == 'linearGradient') {
        across = Offset(n('x2', 1), n('y2'));
        continue;
      }
      if (tag[1] == 'stop') {
        stops.add(_colour(a['stop-color'])!);
        continue;
      }
      final path = switch (tag[1]) {
        'rect' =>
          Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(n('x'), n('y'), n('width'), n('height')),
              Radius.circular(n('rx')),
            ),
          ),
        'circle' =>
          Path()..addOval(
            Rect.fromCircle(center: Offset(n('cx'), n('cy')), radius: n('r')),
          ),
        'ellipse' =>
          Path()..addOval(
            Rect.fromCenter(
              center: Offset(n('cx'), n('cy')),
              width: n('rx') * 2,
              height: n('ry') * 2,
            ),
          ),
        'path' => svgPath(a['d']!),
        _ => null,
      };
      if (path == null) continue;
      final turned = _turn(path, a['transform']);
      Paint? fill;
      if (a['fill']?.startsWith('url(') ?? false) {
        final colours = List<Color>.of(stops);
        final end = Offset(
          across.dx * cardSize.width,
          across.dy * cardSize.height,
        );
        fill = Paint()
          ..shader = LinearGradient(colors: colours)
              .createShader(Offset.zero & cardSize);
        if (end.dx == 0) {
          fill.shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colours,
          ).createShader(Offset.zero & cardSize);
        } else if (end.dy != 0) {
          fill.shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colours,
          ).createShader(Offset.zero & cardSize);
        }
      } else {
        // A shape with no fill named is black, as SVG has it.
        final colour = a['fill'] == null
            ? _colour('#000000', n('fill-opacity', 1))
            : _colour(a['fill'], n('fill-opacity', 1));
        if (colour != null) fill = Paint()..color = colour;
      }
      final line = _colour(a['stroke'], n('stroke-opacity', 1));
      Paint? stroke;
      if (line != null) {
        stroke = Paint()
          ..style = PaintingStyle.stroke
          ..color = line
          ..strokeWidth = n('stroke-width', 1)
          ..strokeCap = a['stroke-linecap'] == 'round'
              ? StrokeCap.round
              : StrokeCap.butt
          ..strokeJoin = a['stroke-linejoin'] == 'round'
              ? StrokeJoin.round
              : StrokeJoin.miter;
      }
      final dashes = a['stroke-dasharray'];
      final drawn = dashes == null ? turned : _dashed(turned, dashes);
      shapes.add((canvas) {
        if (fill != null) canvas.drawPath(turned, fill);
        if (stroke != null) canvas.drawPath(drawn, stroke);
      });
    }
    return _Art(shapes);
  }

  /// `rotate(degrees x y)`, the only transform used.
  static Path _turn(Path path, String? transform) {
    if (transform == null) return path;
    final v = _numbers(transform);
    final (x, y) = v.length > 2 ? (v[1], v[2]) : (0.0, 0.0);
    final m = Matrix4.translationValues(x, y, 0)
      ..rotateZ(v[0] * pi / 180)
      ..translateByDouble(-x, -y, 0, 1);
    return path.transform(m.storage);
  }

  static Path _dashed(Path path, String dashes) {
    final v = _numbers(dashes);
    final on = v.first, off = v.length > 1 ? v[1] : v.first;
    final out = Path();
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += on + off) {
        out.addPath(metric.extractPath(at, at + on), Offset.zero);
      }
    }
    return out;
  }
}

final _number = RegExp(r'-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?');

List<double> _numbers(String text) => [
  for (final m in _number.allMatches(text)) double.parse(m[0]!),
];

/// An SVG path: M L H V C S Q T A Z, absolute and relative.
@visibleForTesting
Path svgPath(String d) {
  final path = Path();
  var at = Offset.zero, start = Offset.zero;
  // The last control point, for the smooth forms S and T.
  Offset? cubic, quad;
  for (final part in RegExp(
    r'([a-df-zA-DF-Z])([^a-df-zA-DF-Z]*)',
  ).allMatches(d)) {
    final command = part[1]!;
    final relative = command == command.toLowerCase();
    final c = command.toUpperCase();
    final v = _numbers(part[2]!);
    if (c == 'Z') {
      path.close();
      at = start;
      continue;
    }
    final size = switch (c) {
      'M' || 'L' || 'T' => 2,
      'H' || 'V' => 1,
      'S' || 'Q' => 4,
      'C' => 6,
      _ => 7,
    };
    for (var i = 0; i + size <= v.length; i += size) {
      Offset p(int k) {
        final o = Offset(v[i + k], v[i + k + 1]);
        return relative ? at + o : o;
      }

      Offset? nextCubic, nextQuad;
      switch (c) {
        case 'M' when i == 0:
          at = start = p(0);
          path.moveTo(at.dx, at.dy);
        case 'M' || 'L':
          at = p(0);
          path.lineTo(at.dx, at.dy);
        case 'H':
          at = Offset(relative ? at.dx + v[i] : v[i], at.dy);
          path.lineTo(at.dx, at.dy);
        case 'V':
          at = Offset(at.dx, relative ? at.dy + v[i] : v[i]);
          path.lineTo(at.dx, at.dy);
        case 'C' || 'S':
          final one = c == 'C' ? p(0) : (cubic == null ? at : at * 2 - cubic);
          final two = p(c == 'C' ? 2 : 0), end = p(c == 'C' ? 4 : 2);
          path.cubicTo(one.dx, one.dy, two.dx, two.dy, end.dx, end.dy);
          nextCubic = two;
          at = end;
        case 'Q' || 'T':
          final one = c == 'Q' ? p(0) : (quad == null ? at : at * 2 - quad);
          final end = p(c == 'Q' ? 2 : 0);
          path.quadraticBezierTo(one.dx, one.dy, end.dx, end.dy);
          nextQuad = one;
          at = end;
        default:
          final end = p(5);
          path.arcToPoint(
            end,
            radius: Radius.elliptical(v[i], v[i + 1]),
            rotation: v[i + 2],
            largeArc: v[i + 3] != 0,
            clockwise: v[i + 4] != 0,
          );
          at = end;
      }
      cubic = nextCubic;
      quad = nextQuad;
    }
  }
  return path;
}
