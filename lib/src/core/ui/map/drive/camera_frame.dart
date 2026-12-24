import 'package:flutter/painting.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';

/// A camera position for one frame, in Mapbox's terms.
final class CameraFrame {
  const CameraFrame({
    required this.center,
    required this.zoom,
    this.bearing = 0,
    this.pitch = 0,
    this.padding = EdgeInsets.zero,
  });

  /// The point shown in the middle of the view minus [padding].
  final MercatorPoint center;
  final double zoom;

  /// Compass degrees, 0..360.
  final double bearing;
  final double pitch;
  final EdgeInsets padding;

  CameraFrame copyWith({double? pitch}) => CameraFrame(
    center: center,
    zoom: zoom,
    bearing: bearing,
    pitch: pitch ?? this.pitch,
    padding: padding,
  );

  /// Whether both would draw the same picture, within a fraction of a pixel.
  bool looksLike(CameraFrame other) {
    final double pixel = MercatorPoint.unitsPerPixel(zoom);
    return (center.x - other.center.x).abs() < 0.05 * pixel &&
        (center.y - other.center.y).abs() < 0.05 * pixel &&
        (zoom - other.zoom).abs() < 0.0005 &&
        shortestTurn(bearing, other.bearing).abs() < 0.01 &&
        (pitch - other.pitch).abs() < 0.01 &&
        (padding.top - other.padding.top).abs() < 0.1 &&
        (padding.bottom - other.padding.bottom).abs() < 0.1 &&
        (padding.left - other.padding.left).abs() < 0.1 &&
        (padding.right - other.padding.right).abs() < 0.1;
  }
}
