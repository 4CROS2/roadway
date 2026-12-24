import 'dart:math' as math;

import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_track.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';

/// Where the vehicle is drawn in one frame.
final class VehicleFrame {
  const VehicleFrame({
    required this.position,
    required this.heading,
    required this.speed,
    this.along,
  });

  final MercatorPoint position;

  /// Compass degrees, 0..360.
  final double heading;

  /// Metres per second, eased.
  final double speed;

  /// Metres along the route; null off it.
  final double? along;
}

/// Turns one GPS fix a second into continuous movement. Between fixes the
/// vehicle keeps its speed, along the route while it is on it; when a fix
/// disagrees with where it was drawn, the difference melts away instead of
/// showing as a jump.
final class VehicleTracker {
  /// A fix further than this from the drawn vehicle is a jump, in metres.
  static const double jumpDistance = 200;

  /// Seconds the vehicle keeps its speed without a fix, before coasting to a
  /// stop: a tunnel must not send it far down the wrong road.
  static const double _reckoning = 2;
  static const double _coasting = 1;

  static const double _onRouteWithin = 35;
  static const double _onRouteTurn = 75;

  /// Below this GPS speed is noise.
  static const double _still = 0.4;

  static const double _correctionOmega = 2.4;
  static const double _headingOmega = 5;
  static const double _speedOmega = 1.6;

  RouteTrack? _route;
  DrivePose? _fix;
  double _age = 0;

  late MercatorPoint _base;
  double _baseHeading = 0;
  double _speed = 0;

  /// Metres along the route of the fix; null when it is off the route.
  double? _baseAlong;

  // What is left of past corrections: along the route, and across the map in
  // metres east and north.
  final CriticalSpring _slide = CriticalSpring();
  final CriticalSpring _east = CriticalSpring();
  final CriticalSpring _north = CriticalSpring();

  final CriticalSpring _heading = CriticalSpring();
  final CriticalSpring _easedSpeed = CriticalSpring();

  double? _drawnAlong;
  double _drawnSpeed = 0;
  VehicleFrame? _frame;
  bool _settled = true;
  bool _jumped = false;

  /// The last frame drawn; null before the first fix.
  VehicleFrame? get frame => _frame;

  /// Nothing moves until the next fix.
  bool get isSettled => _settled;

  /// Whether the vehicle jumped since the last call.
  bool takeJump() {
    final bool jumped = _jumped;
    _jumped = false;
    return jumped;
  }

  void setRoute(RouteTrack? route) {
    _route = route;
    _drawnAlong = null;
    final DrivePose? fix = _fix;
    if (fix != null) _rebase(fix, age: _age);
  }

  /// Takes a new fix.
  void update(DrivePose fix) {
    final VehicleFrame? frame = _frame;
    final MercatorPoint point = MercatorPoint.fromGeo(fix.position);
    if (frame == null || frame.position.metersTo(point) > jumpDistance) {
      _snap(fix);
      _jumped = frame != null;
    } else {
      _rebase(fix, age: 0);
    }
  }

  VehicleFrame? advance(double dt) {
    if (_fix == null) return null;
    _age += dt;
    _slide.step(0, dt, _correctionOmega);
    _east.step(0, dt, _correctionOmega);
    _north.step(0, dt, _correctionOmega);
    return _draw(dt);
  }

  void _snap(DrivePose fix) {
    for (final CriticalSpring spring in <CriticalSpring>[
      _slide,
      _east,
      _north,
    ]) {
      spring.snap(0);
    }
    _drawnAlong = null;
    _place(fix, age: 0);
    _heading.snap(_targetHeading(_baseAlong));
    _easedSpeed.snap(_speed);
    _draw(0);
  }

  void _place(DrivePose fix, {required double age}) {
    _fix = fix;
    _age = age;
    _speed = fix.speed < _still ? 0 : fix.speed;
    _base = MercatorPoint.fromGeo(fix.position);
    _baseHeading = fix.heading;
    _baseAlong = null;
    _settled = false;
    final TrackHit? hit = _route?.project(
      _base,
      heading: fix.heading,
      near: _drawnAlong,
    );
    if (hit != null &&
        hit.offset < _onRouteWithin &&
        (_speed == 0 ||
            shortestTurn(fix.heading, hit.heading).abs() < _onRouteTurn)) {
      _baseAlong = hit.along;
    }
  }

  /// Starts from a new fix without moving the drawn vehicle: the position and
  /// speed it had carry over as a correction to melt away.
  void _rebase(DrivePose fix, {required double age}) {
    final VehicleFrame frame = _frame!;
    final double? drawnAlong = _drawnAlong;
    _place(fix, age: age);

    final double? along = _baseAlong;
    final double rate = _speed * _travelRate(age);
    if (along != null &&
        drawnAlong != null &&
        (drawnAlong - along).abs() < jumpDistance) {
      _slide
        ..value = drawnAlong - (along + _speed * _travelTime(age))
        ..velocity = _drawnSpeed - rate;
      return;
    }

    _slide.snap(0);
    final MercatorPoint start = _reckoned(null);
    final double scale = start.metersPerUnit;
    final double drawn = frame.heading * math.pi / 180;
    final double next = _targetHeading(along) * math.pi / 180;
    _east
      ..value = (frame.position.x - start.x) * scale
      ..velocity = _drawnSpeed * math.sin(drawn) - rate * math.sin(next);
    _north
      ..value = (start.y - frame.position.y) * scale
      ..velocity = _drawnSpeed * math.cos(drawn) - rate * math.cos(next);
    _drawnAlong = null;
  }

  VehicleFrame _draw(double dt) {
    final RouteTrack? route = _route;
    final double? base = _baseAlong;
    double? along;
    double speed = _speed * _travelRate(_age);
    if (route != null && base != null) {
      final double reckoned = base + _speed * _travelTime(_age);
      along = (reckoned + _slide.value).clamp(0, route.length);
      speed += _slide.velocity;
      final double? previous = _drawnAlong;
      if (previous != null && along < previous && previous - along < 40) {
        // Drawn a little ahead of the truth: wait for it, do not reverse.
        along = previous;
        _slide
          ..value = along - reckoned
          ..velocity = -_speed * _travelRate(_age);
        speed = 0;
      }
      _drawnAlong = along;
    }
    _drawnSpeed = math.max(0, speed);

    final MercatorPoint start = _reckoned(along);
    final double units = 1 / start.metersPerUnit;
    final MercatorPoint position = start.translate(
      _east.value * units,
      -_north.value * units,
    );

    final double heading = _targetHeading(along);
    _heading.stepAngle(heading, dt, _headingOmega);
    _easedSpeed.step(_speed * _travelRate(_age), dt, _speedOmega);

    _settled =
        _drawnSpeed < 0.02 &&
        _speed * _travelRate(_age) < 0.02 &&
        _east.isAt(0, 0.02) &&
        _north.isAt(0, 0.02) &&
        shortestTurn(_heading.value, heading).abs() < 0.05 &&
        _heading.velocity.abs() < 0.05 &&
        _easedSpeed.value < 0.05;

    return _frame = VehicleFrame(
      position: position,
      heading: wrapDegrees(_heading.value),
      speed: math.max(0, _easedSpeed.value),
      along: along,
    );
  }

  /// Where the last fix says the vehicle is now, before corrections.
  MercatorPoint _reckoned(double? along) {
    final RouteTrack? route = _route;
    final double? base = _baseAlong;
    if (route != null && base != null) {
      return route.pointAt(along ?? base + _speed * _travelTime(_age));
    }
    return _base.travel(_baseHeading, _speed * _travelTime(_age));
  }

  double _targetHeading(double? along) {
    final RouteTrack? route = _route;
    return route == null || along == null
        ? _baseHeading
        : route.headingAt(along);
  }

  /// Seconds of travel at full speed that [age] seconds after a fix count for.
  static double _travelTime(double age) => age <= _reckoning
      ? age
      : _reckoning + _coasting * (1 - math.exp((_reckoning - age) / _coasting));

  /// Derivative of [_travelTime].
  static double _travelRate(double age) =>
      age <= _reckoning ? 1 : math.exp((_reckoning - age) / _coasting);
}
