import 'dart:math' as math;

import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';

/// Looking around by turning the device: gyroscope rates added up into a
/// bounded turn and tilt that drift back to the centre.
///
/// Rates are split along gravity rather than the device's own axes, so it
/// works the same in portrait, in either landscape and on a leaning mount.
final class GyroLook {
  static const double maxYaw = 60;
  static const double maxPitch = 18;

  /// rad/s; slower is sensor noise.
  static const double _deadZone = 0.02;

  /// Seconds to lose about two thirds of the turn.
  static const double _recentre = 7;
  static const double _omega = 14;
  static const double _gravityEase = 0.08;

  double _targetYaw = 0;
  double _targetPitch = 0;
  final CriticalSpring _yaw = CriticalSpring();
  final CriticalSpring _pitch = CriticalSpring();

  // Up, in device axes (x right, y to the top edge, z out of the screen).
  double _upX = 0;
  double _upY = 1;
  double _upZ = 0;

  // The screen's horizontal, pointing right as the traveller sees it.
  double _rightX = 1;
  double _rightY = 0;

  /// Degrees to turn the camera, positive to the right.
  double get yaw => _yaw.value;

  /// Degrees to raise the camera towards the sky.
  double get pitch => _pitch.value;

  bool get isSettled =>
      _targetYaw == 0 &&
      _targetPitch == 0 &&
      _yaw.isAt(0, 0.02) &&
      _pitch.isAt(0, 0.02);

  /// An accelerometer reading: at rest it points up.
  void addGravity(double x, double y, double z) {
    final double length = math.sqrt(x * x + y * y + z * z);
    if (length < 1) return;
    _upX += (x / length - _upX) * _gravityEase;
    _upY += (y / length - _upY) * _gravityEase;
    _upZ += (z / length - _upZ) * _gravityEase;
    final double flat = math.sqrt(_upX * _upX + _upY * _upY);
    // Lying flat there is no telling which side is up; keep the last one.
    if (flat < 0.25) return;
    _rightX = _upY / flat;
    _rightY = -_upX / flat;
  }

  /// A gyroscope reading, in rad/s, lasting [dt] seconds.
  void addRotation(double x, double y, double z, double dt) {
    final double up = math.sqrt(_upX * _upX + _upY * _upY + _upZ * _upZ);
    if (up < 0.1) return;
    final double turn = -_live((x * _upX + y * _upY + z * _upZ) / up);
    final double tilt = _live(x * _rightX + y * _rightY);
    const double degrees = 180 / math.pi;
    _targetYaw = (_targetYaw + turn * dt * degrees).clamp(-maxYaw, maxYaw);
    _targetPitch = (_targetPitch + tilt * dt * degrees).clamp(
      -maxPitch,
      maxPitch,
    );
  }

  /// Moves [dt] seconds on. [vehicleTurn] is how many degrees the vehicle
  /// turned meanwhile: the device turned with it and the camera already
  /// follows, so it must not count twice.
  void advance(double dt, {double vehicleTurn = 0}) {
    if (_targetYaw != 0) {
      _targetYaw = (_targetYaw - vehicleTurn).clamp(-maxYaw, maxYaw);
    }
    final double keep = math.exp(-dt / _recentre);
    _targetYaw = _rest(_targetYaw * keep);
    _targetPitch = _rest(_targetPitch * keep);
    _yaw.step(_targetYaw, dt, _omega);
    _pitch.step(_targetPitch, dt, _omega);
  }

  /// Looks ahead again, gliding.
  void release() {
    _targetYaw = 0;
    _targetPitch = 0;
  }

  static double _live(double rate) => rate.abs() <= _deadZone
      ? 0
      : rate - (rate.isNegative ? -_deadZone : _deadZone);

  static double _rest(double degrees) => degrees.abs() < 0.05 ? 0 : degrees;
}
