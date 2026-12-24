import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:roadway/src/core/ui/map/drive/camera_frame.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_framing.dart';
import 'package:roadway/src/core/ui/map/drive/vehicle_tracker.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';

/// Moves the driving camera, frame by frame. It either chases the vehicle or
/// holds a fixed frame, and glides whenever what it looks at changes.
final class DriveCameraRig {
  /// How far down the free area the vehicle stands: 0 top, 1 bottom.
  static const double vehicleHeight = 0.78;

  /// Where the horizon should fall in the free area, and the tilt it may take
  /// to get there.
  static const double _horizonHeight = 0.12;
  static const double _minHorizonPitch = 70;
  static const double _maxHorizonPitch = 75;

  static const double _horizonZoom = 18.2;
  static const double _overheadZoom = 17.6;

  /// Zoom levels given up at [_fast] metres per second (108 km/h).
  static const double _speedZoom = 1.3;
  static const double _fast = 30;

  // Stiffness, in 1/s: see [CriticalSpring.step].
  static const double _glide = 3;
  static const double _bearingOmega = 3.2;
  static const double _zoomOmega = 1.2;

  static const double _overheadYaw = 0.25;
  static const double _overheadPan = 3;

  Size _size = Size.zero;
  EdgeInsets _free = EdgeInsets.zero;
  DriveCameraMode _mode = DriveCameraMode.horizon;

  /// The frame held; null while chasing the vehicle.
  CameraFrame? _held;

  MercatorPoint _center = const MercatorPoint(0.5, 0.5);
  final CriticalSpring _zoom = CriticalSpring();
  final CriticalSpring _bearing = CriticalSpring();
  final CriticalSpring _pitch = CriticalSpring();
  final CriticalSpring _left = CriticalSpring();
  final CriticalSpring _top = CriticalSpring();
  final CriticalSpring _right = CriticalSpring();
  final CriticalSpring _bottom = CriticalSpring();

  // The way from where the camera was to its new subject: the distance left,
  // melted by [_blend] and, when the zoom changes a lot, tied to it so the
  // subject grows in place instead of sweeping past.
  final CriticalSpring _blend = CriticalSpring();
  double _offsetX = 0;
  double _offsetY = 0;
  double _startScale = 1;
  bool _zoomTied = false;

  /// A change of subject or mode is still gliding.
  bool _gliding = false;
  bool _retarget = false;
  bool _placed = false;
  bool _settled = false;

  /// The camera stands still until something changes.
  bool get isSettled => _settled && _placed;

  /// The view's size and the area panels cover.
  void layout(Size size, EdgeInsets padding) {
    if (size == _size && padding == _free) return;
    _size = size;
    _free = padding;
    _gliding = true;
    _settled = false;
  }

  void setMode(DriveCameraMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _gliding = true;
    _settled = false;
  }

  /// Chases the vehicle, gliding to it from wherever the camera is.
  void chase() {
    _held = null;
    _startGlide();
  }

  /// Glides to [frame] and stays there.
  void hold(CameraFrame frame) {
    _held = frame;
    _startGlide();
  }

  /// The tilt [mode] uses in this view.
  double pitchOf(DriveCameraMode mode) {
    if (mode == DriveCameraMode.overhead) return 0;
    if (_size.isEmpty) return _minHorizonPitch;
    // Mapbox moves the vanishing point along with the padding, so the horizon
    // sits a fixed distance above the vehicle for each tilt.
    final double above = _freeHeight * (vehicleHeight - _horizonHeight);
    final double angle = math.atan(
      above / (_size.height * RouteFraming.cameraDistance),
    );
    return (90 - angle * 180 / math.pi).clamp(
      _minHorizonPitch,
      _maxHorizonPitch,
    );
  }

  /// The camera is at [frame] now, moved by someone else; [yaw] and [pitch]
  /// are what the gyroscope adds on top.
  void adopt(CameraFrame frame, {double yaw = 0, double pitch = 0}) {
    final double tilt = _tiltShare(frame.pitch);
    _center = frame.center;
    _zoom.snap(frame.zoom);
    _bearing.snap(frame.bearing - yaw * _yawGain(tilt));
    _pitch.snap(frame.pitch - pitch * tilt);
    _left.snap(frame.padding.left);
    _top.snap(frame.padding.top);
    _right.snap(frame.padding.right);
    _bottom.snap(frame.padding.bottom);
    _blend.snap(0);
    _placed = true;
    _settled = false;
  }

  /// Goes straight to the target on the next frame.
  void snap() {
    _placed = false;
    _settled = false;
  }

  /// The camera [dt] seconds later, or null with nothing to look at yet.
  /// [yaw] and [pitch] turn it away from its target, in degrees; [instant]
  /// skips glides but keeps following smoothly.
  CameraFrame? advance(
    double dt, {
    VehicleFrame? vehicle,
    double yaw = 0,
    double pitch = 0,
    bool instant = false,
  }) {
    final CameraFrame? target = _held ?? _chaseFrame(vehicle);
    if (target == null || _size.isEmpty) return null;

    if (!_placed || (instant && (_gliding || _retarget))) {
      adopt(target);
      _retarget = false;
      _gliding = false;
    }
    if (_retarget) {
      _retarget = false;
      _offsetX = _center.x - target.center.x;
      _offsetY = _center.y - target.center.y;
      _startScale = MercatorPoint.unitsPerPixel(_zoom.value);
      _zoomTied = (_zoom.value - target.zoom).abs() > 1;
      _blend.snap(1);
    }

    _zoom.step(target.zoom, dt, _gliding ? _glide : _zoomOmega);
    _bearing.stepAngle(target.bearing, dt, _bearingOmega);
    _pitch.step(target.pitch, dt, _glide);
    _left.step(target.padding.left, dt, _glide);
    _top.step(target.padding.top, dt, _glide);
    _right.step(target.padding.right, dt, _glide);
    _bottom.step(target.padding.bottom, dt, _glide);

    double left = 1;
    if (_zoomTied) {
      final double end = MercatorPoint.unitsPerPixel(target.zoom);
      final double now = MercatorPoint.unitsPerPixel(_zoom.value);
      final double span = _startScale - end;
      left = span == 0 ? 0 : ((now - end) / span).clamp(0, 1);
    }
    if (!_zoomTied || (_zoom.value - target.zoom).abs() < 0.3) {
      _blend.step(0, dt, _glide);
    }
    if (_blend.value.abs() < 1e-5) _blend.snap(0);
    left *= _blend.value;
    _center = target.center.translate(_offsetX * left, _offsetY * left);

    final double pixel = MercatorPoint.unitsPerPixel(_zoom.value);
    final bool arrived =
        _blend.value == 0 &&
        _zoom.isAt(target.zoom, 0.002) &&
        _pitch.isAt(target.pitch, 0.02) &&
        _left.isAt(target.padding.left, 0.2) &&
        _top.isAt(target.padding.top, 0.2) &&
        _right.isAt(target.padding.right, 0.2) &&
        _bottom.isAt(target.padding.bottom, 0.2);
    if (arrived) _gliding = false;
    _settled =
        arrived &&
        shortestTurn(_bearing.value, target.bearing).abs() < 0.02 &&
        _bearing.velocity.abs() < 0.02;

    final double tilt = _tiltShare(_pitch.value);
    final double bearing = wrapDegrees(_bearing.value + yaw * _yawGain(tilt));
    // From above there is no looking around: lean over the map instead.
    final double lean = _overheadPan * (1 - tilt) * pixel;
    final double radians = bearing * math.pi / 180;
    final double aside = yaw * lean;
    final double ahead = pitch * lean;
    return CameraFrame(
      center: _center.translate(
        aside * math.cos(radians) + ahead * math.sin(radians),
        aside * math.sin(radians) - ahead * math.cos(radians),
      ),
      zoom: _zoom.value,
      bearing: bearing,
      pitch: (_pitch.value + pitch * tilt).clamp(0, 82),
      padding: EdgeInsets.fromLTRB(
        math.max(0, _left.value),
        math.max(0, _top.value),
        math.max(0, _right.value),
        math.max(0, _bottom.value),
      ),
    );
  }

  CameraFrame? _chaseFrame(VehicleFrame? vehicle) {
    if (vehicle == null) return null;
    final double fast = (vehicle.speed / _fast).clamp(0, 1);
    final double base = _mode == DriveCameraMode.horizon
        ? _horizonZoom
        : _overheadZoom;
    return CameraFrame(
      center: vehicle.position,
      zoom: base - _speedZoom * fast,
      bearing: vehicle.heading,
      pitch: pitchOf(_mode),
      // Mapbox centres its subject in the padded area; pad the top more to
      // bring the vehicle down.
      padding: EdgeInsets.fromLTRB(
        _free.left,
        _free.top + _freeHeight * (2 * vehicleHeight - 1),
        _free.right,
        _free.bottom,
      ),
    );
  }

  void _startGlide() {
    _retarget = true;
    _gliding = true;
    _settled = false;
  }

  double get _freeHeight => math.max(0, _size.height - _free.vertical);

  /// 0 looking straight down, 1 at driving tilt.
  static double _tiltShare(double pitch) =>
      (pitch / _minHorizonPitch).clamp(0, 1);

  static double _yawGain(double tilt) =>
      _overheadYaw + (1 - _overheadYaw) * tilt;
}
