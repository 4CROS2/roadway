import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// Something drawn over a map in its own projection.
sealed class MapOverlay {
  const MapOverlay();
}

/// A line along [points]. [drawn] (0..1) traces it from its first point, for
/// the route drawing itself in.
final class MapPolyline extends MapOverlay {
  const MapPolyline({
    required this.points,
    required this.color,
    this.width = 4,
    this.casing,
    this.drawn,
  });

  final List<GeoPoint> points;
  final Color color;
  final double width;

  /// A wider line underneath, to separate the route from the map.
  final Color? casing;
  final ValueListenable<double>? drawn;
}

/// A round marker at [point]: a filled dot with a ring, or a hollow ring.
final class MapMarker extends MapOverlay {
  const MapMarker({
    required this.point,
    required this.color,
    this.radius = 6,
    this.ring,
    this.filled = true,
  });

  final GeoPoint point;
  final Color color;
  final double radius;
  final Color? ring;
  final bool filled;
}

/// Paints [overlays] projected through [viewport], in list order.
class MapOverlayPainter extends CustomPainter {
  MapOverlayPainter({
    required this.viewport,
    required this.overlays,
    super.repaint,
  });

  final MapViewport viewport;
  final List<MapOverlay> overlays;

  @override
  void paint(Canvas canvas, Size size) {
    for (final MapOverlay overlay in overlays) {
      switch (overlay) {
        case MapPolyline():
          _paintPolyline(canvas, overlay);
        case MapMarker():
          _paintMarker(canvas, overlay);
      }
    }
  }

  void _paintPolyline(Canvas canvas, MapPolyline line) {
    if (line.points.length < 2) return;
    final List<Offset> projected = viewport.projectAll(line.points);
    Path path = Path()..addPolygon(projected, false);

    final double drawn = line.drawn?.value ?? 1;
    if (drawn <= 0) return;
    if (drawn < 1) {
      final Path partial = Path();
      for (final ui.PathMetric metric in path.computeMetrics()) {
        partial.addPath(
          metric.extractPath(0, metric.length * drawn),
          Offset.zero,
        );
      }
      path = partial;
    }

    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (line.casing case final Color casing) {
      canvas.drawPath(
        path,
        stroke
          ..color = casing
          ..strokeWidth = line.width + 4,
      );
    }
    canvas.drawPath(
      path,
      stroke
        ..color = line.color
        ..strokeWidth = line.width,
    );
  }

  void _paintMarker(Canvas canvas, MapMarker marker) {
    final Offset center = viewport.project(marker.point);
    if (marker.ring case final Color ring) {
      canvas.drawCircle(center, marker.radius + 3, Paint()..color = ring);
    }
    canvas.drawCircle(
      center,
      marker.radius,
      Paint()
        ..color = marker.color
        ..style = marker.filled ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant MapOverlayPainter oldDelegate) =>
      oldDelegate.viewport != viewport || oldDelegate.overlays != overlays;
}
