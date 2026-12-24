import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The Roadway mark: a folded map, three panels with the middle one in
/// shade, and an amber route from a start ring to a flag.
///
/// One drawing serves the app icon (exported by `tool/icon`) and the launch
/// animation, which unfolds it through [RoadwayMarkFrame].
abstract final class RoadwayMarkColors {
  static const Color panel = Color(0xFF2458D8);
  static const Color fold = Color(0xFF173B9E);
  static const Color route = Color(0xFFFFB020);

  /// The splash and icon ground in light and dark appearance.
  static const Color paper = Color(0xFFFFFFFF);
  static const Color night = Color(0xFF0B1220);
}

/// How far each step of the mark is drawn, 0 (absent) to 1 (in place).
@immutable
final class RoadwayMarkFrame {
  const RoadwayMarkFrame({
    this.unfold = 1,
    this.start = 1,
    this.route = 1,
    this.flag = 1,
  });

  /// Everything in place.
  static const RoadwayMarkFrame complete = RoadwayMarkFrame();

  /// The middle panel, then the side panels opening out of it.
  final double unfold;

  /// The start ring popping in.
  final double start;

  /// The share of the route drawn.
  final double route;

  /// The flag rising on its pole.
  final double flag;

  @override
  bool operator ==(Object other) =>
      other is RoadwayMarkFrame &&
      other.unfold == unfold &&
      other.start == start &&
      other.route == route &&
      other.flag == flag;

  @override
  int get hashCode => Object.hash(unfold, start, route, flag);
}

/// Paints the mark into a square centred in the canvas. [background] fills
/// the whole canvas first (the icon's tile); [scale] shrinks the map around
/// the centre (Android adaptive icons crop to a central circle).
/// [monochrome] paints the map in white with the route cut out of it, on
/// transparent (Android's themed icon).
class RoadwayMarkPainter extends CustomPainter {
  RoadwayMarkPainter({
    this.frame = RoadwayMarkFrame.complete,
    this.background,
    this.scale = 1,
    this.monochrome = false,
  });

  final RoadwayMarkFrame frame;
  final Color? background;
  final double scale;
  final bool monochrome;

  // The map's corners: three panels, zigzag.
  static const List<Offset> _top = <Offset>[
    Offset(0.20, 0.27),
    Offset(0.40, 0.22),
    Offset(0.60, 0.27),
    Offset(0.80, 0.22),
  ];
  static const List<Offset> _bottom = <Offset>[
    Offset(0.20, 0.78),
    Offset(0.40, 0.73),
    Offset(0.60, 0.78),
    Offset(0.80, 0.73),
  ];

  static const Offset _start = Offset(0.27, 0.66);
  static const Offset _goal = Offset(0.70, 0.43);
  static const double _poleTop = 0.29;

  static final Path _route = Path()
    ..moveTo(_start.dx, _start.dy)
    ..cubicTo(0.36, 0.48, 0.47, 0.61, 0.54, 0.50)
    ..cubicTo(0.60, 0.40, 0.64, 0.45, _goal.dx, _goal.dy);

  @override
  void paint(Canvas canvas, Size size) {
    if (background case final Color color) {
      canvas.drawRect(Offset.zero & size, Paint()..color = color);
    }
    final double side = size.shortestSide;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(side * scale);
    canvas.translate(-0.5, -0.5);
    if (monochrome) {
      canvas.saveLayer(const Rect.fromLTWH(-1, -1, 3, 3), Paint());
    }
    _paintPanels(canvas);
    _paintRoute(canvas);
    _paintFlag(canvas);
    if (monochrome) canvas.restore();
    canvas.restore();
  }

  void _paintPanels(Canvas canvas) {
    final double t = frame.unfold.clamp(0.0, 1.0);
    if (t == 0) return;
    // The middle panel grows from its centre line first...
    final double middle = Curves.easeOutCubic.transform(
      (t / 0.45).clamp(0.0, 1.0),
    );
    // ...then each side opens out from the fold it shares with it.
    final double sides = Curves.easeOutBack.transform(
      ((t - 0.3) / 0.7).clamp(0.0, 1.0),
    );

    final Paint shade = Paint()
      ..color = monochrome ? Colors.white : RoadwayMarkColors.fold;
    final Paint face = Paint()
      ..color = monochrome ? Colors.white : RoadwayMarkColors.panel;

    if (sides > 0) {
      canvas.drawPath(
        _quad(
          Offset.lerp(_top[1], _top[0], sides)!,
          _top[1],
          _bottom[1],
          Offset.lerp(_bottom[1], _bottom[0], sides)!,
        ),
        face,
      );
      canvas.drawPath(
        _quad(
          _top[2],
          Offset.lerp(_top[2], _top[3], sides)!,
          Offset.lerp(_bottom[2], _bottom[3], sides)!,
          _bottom[2],
        ),
        face,
      );
    }
    final double cx = (_top[1].dx + _top[2].dx) / 2;
    Offset squeeze(Offset p) => Offset(cx + (p.dx - cx) * middle, p.dy);
    canvas.drawPath(
      _quad(
        squeeze(_top[1]),
        squeeze(_top[2]),
        squeeze(_bottom[2]),
        squeeze(_bottom[1]),
      ),
      shade,
    );
  }

  static Path _quad(Offset a, Offset b, Offset c, Offset d) =>
      Path()..addPolygon(<Offset>[a, b, c, d], true);

  Paint _ink(double width) => Paint()
    ..color = monochrome ? Colors.black : RoadwayMarkColors.route
    ..blendMode = monochrome ? BlendMode.clear : BlendMode.srcOver
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _fill() => Paint()
    ..color = monochrome ? Colors.black : RoadwayMarkColors.route
    ..blendMode = monochrome ? BlendMode.clear : BlendMode.srcOver;

  void _paintRoute(Canvas canvas) {
    final double drawn = Curves.easeInOutCubic.transform(
      frame.route.clamp(0.0, 1.0),
    );
    if (drawn > 0) {
      final ui.PathMetric metric = _route.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * drawn),
        _ink(0.042),
      );
    }
    // The start ring over the route's first stretch.
    final double pop = Curves.elasticOut.transform(frame.start.clamp(0.0, 1.0));
    if (pop > 0) {
      canvas.drawCircle(_start, 0.046 * pop, _fill());
      canvas.drawCircle(
        _start,
        0.02 * pop,
        Paint()..color = monochrome ? Colors.white : RoadwayMarkColors.panel,
      );
    }
  }

  void _paintFlag(Canvas canvas) {
    final double t = frame.flag.clamp(0.0, 1.0);
    if (t == 0) return;
    final double pole = Curves.easeOutCubic.transform(
      (t / 0.5).clamp(0.0, 1.0),
    );
    final double cloth = Curves.easeOutBack.transform(
      ((t - 0.4) / 0.6).clamp(0.0, 1.0),
    );
    final double top = ui.lerpDouble(_goal.dy, _poleTop, pole)!;
    canvas.drawLine(
      _goal,
      Offset(_goal.dx, top),
      _ink(0.022)..strokeCap = StrokeCap.butt,
    );
    if (cloth == 0) return;
    canvas.drawPath(
      Path()
        ..moveTo(_goal.dx, top - 0.005)
        ..lineTo(_goal.dx + 0.09 * cloth, top + 0.03)
        ..lineTo(_goal.dx, top + 0.065)
        ..close(),
      _fill(),
    );
  }

  @override
  bool shouldRepaint(RoadwayMarkPainter oldDelegate) =>
      oldDelegate.frame != frame ||
      oldDelegate.background != background ||
      oldDelegate.scale != scale ||
      oldDelegate.monochrome != monochrome;
}
