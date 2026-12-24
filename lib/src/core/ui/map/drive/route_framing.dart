import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive/camera_frame.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';

/// Finds the tilted camera that shows a whole route inside a padded view.
abstract final class RouteFraming {
  /// Distance from the camera to its centre, in view heights: Mapbox looks
  /// through a vertical field of view of 36.87°.
  static const double cameraDistance = 1.5;

  static const double _minZoom = 2;
  static const double _maxZoom = 16;
  static const int _maxPoints = 160;

  static CameraFrame fit(
    List<GeoPoint> route, {
    required Size size,
    required EdgeInsets padding,
    double pitch = 0,
    double bearing = 0,
  }) {
    assert(route.isNotEmpty, 'Nothing to frame');
    final int stride = math.max(1, (route.length / _maxPoints).ceil());
    final double turn = bearing * math.pi / 180;
    final double cosTurn = math.cos(turn);
    final double sinTurn = math.sin(turn);
    // Turned so x runs right and y away from the camera.
    final List<(double, double)> points = <(double, double)>[
      for (int i = 0; i < route.length; i += stride)
        _turned(route[i], cosTurn, sinTurn),
      _turned(route.last, cosTurn, sinTurn),
    ];

    final double halfWidth = math.max(1, (size.width - padding.horizontal) / 2);
    final double halfHeight = math.max(1, (size.height - padding.vertical) / 2);
    final double distance = math.max(1, size.height) * cameraDistance;

    double low = _minZoom;
    double high = _maxZoom;
    (double, double) center = _bounds(points);
    for (int i = 0; i < 24; i++) {
      final double zoom = (low + high) / 2;
      final (double, double)? fitted = _center(
        points,
        zoom: zoom,
        tilt: pitch * math.pi / 180,
        distance: distance,
        halfWidth: halfWidth,
        halfHeight: halfHeight,
      );
      if (fitted == null) {
        high = zoom;
      } else {
        low = zoom;
        center = fitted;
      }
    }

    final (double x, double y) = center;
    return CameraFrame(
      center: MercatorPoint(
        x * cosTurn + y * sinTurn,
        x * sinTurn - y * cosTurn,
      ),
      zoom: low,
      bearing: bearing,
      pitch: pitch,
      padding: padding,
    );
  }

  /// The centre that balances the route in the view at [zoom], or null when
  /// it does not fit.
  static (double, double)? _center(
    List<(double, double)> points, {
    required double zoom,
    required double tilt,
    required double distance,
    required double halfWidth,
    required double halfHeight,
  }) {
    final double unit = MercatorPoint.unitsPerPixel(zoom);
    final double cosTilt = math.cos(tilt);
    final double sinTilt = math.sin(tilt);
    double cx = _bounds(points).$1;
    double cy = _bounds(points).$2;
    for (int pass = 0; pass < 12; pass++) {
      double left = double.infinity, bottom = double.infinity;
      double right = -double.infinity, top = -double.infinity;
      for (final (double px, double py) in points) {
        final double x = (px - cx) / unit;
        final double y = (py - cy) / unit;
        final double depth = distance + y * sinTilt;
        // Behind the camera, or so close that it would fill the view.
        if (depth < distance * 0.15) return null;
        final double sx = x * distance / depth;
        final double sy = y * cosTilt * distance / depth;
        left = math.min(left, sx);
        right = math.max(right, sx);
        bottom = math.min(bottom, sy);
        top = math.max(top, sy);
      }
      if (right - left > 2 * halfWidth || top - bottom > 2 * halfHeight) {
        return null;
      }
      final double sx = (left + right) / 2;
      final double sy = (bottom + top) / 2;
      if (sx.abs() < 0.5 && sy.abs() < 0.5) return (cx, cy);
      final double y = sy * distance / (distance * cosTilt - sy * sinTilt);
      cx += sx * (distance + y * sinTilt) / distance * unit;
      cy += y * unit;
    }
    return (cx, cy);
  }

  static (double, double) _turned(GeoPoint geo, double cos, double sin) {
    final MercatorPoint point = MercatorPoint.fromGeo(geo);
    return (point.x * cos + point.y * sin, point.x * sin - point.y * cos);
  }

  static (double, double) _bounds(List<(double, double)> points) {
    double left = double.infinity, bottom = double.infinity;
    double right = -double.infinity, top = -double.infinity;
    for (final (double x, double y) in points) {
      left = math.min(left, x);
      right = math.max(right, x);
      bottom = math.min(bottom, y);
      top = math.max(top, y);
    }
    return ((left + right) / 2, (bottom + top) / 2);
  }
}
