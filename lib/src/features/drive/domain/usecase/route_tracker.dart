import 'dart:math' as math;

import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_line.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';

/// A fix placed on the route.
final class TrackedFix {
  const TrackedFix({
    required this.position,
    required this.heading,
    required this.speed,
    required this.along,
    required this.onRoute,
    required this.offRoute,
    required this.arrived,
  });

  /// On the route when [onRoute]; otherwise what the device said.
  final GeoPoint position;

  /// Compass degrees.
  final double heading;

  /// Metres per second.
  final double speed;

  /// Metres of the route left behind; does not move while off it.
  final double along;
  final bool onRoute;

  /// Away from the route long enough to be sure. Between leaving the route
  /// and being sure, neither this nor [onRoute] is true.
  final bool offRoute;
  final bool arrived;
}

/// Follows the vehicle along one route, a fix at a time.
///
/// Each fix is looked for a little ahead of the last one, so a road the route
/// takes twice, or a bend that comes back next to itself, does not make the
/// vehicle jump. The progress never goes backwards.
final class RouteTracker {
  RouteTracker(this.line);

  /// Less precise fixes are ignored, in metres.
  static const double maxAccuracy = 100;

  /// How far from the route the vehicle can be and still be on it.
  static const double tolerance = 50;

  static const double _arrival = 60;

  /// How far ahead of the last match the next one is looked for, in metres,
  /// besides what the vehicle can have driven since.
  static const double _ahead = 200;
  static const int _offRouteFixes = 3;
  static const Duration _offRouteAfter = Duration(seconds: 4);

  /// Below this speed (m/s) the device's course means nothing.
  static const double _courseSpeed = 2;

  /// The fastest the vehicle is expected to go, in m/s, to know how far it
  /// can be since the last match.
  static const double _topSpeed = 50;

  final RouteLine line;

  bool _matched = false;
  double _along = 0;
  double _heading = 0;

  /// How far the last match can be ahead of the vehicle, given its accuracy.
  double _slack = 0;
  DateTime? _matchedAt;
  int _away = 0;
  DateTime? _awaySince;

  /// Metres of the route left behind.
  double get along => _along;

  /// Places [fix], received at [now]. Null when it is too imprecise to use.
  TrackedFix? track(GeoFix fix, DateTime now) {
    if (fix.accuracy > maxAccuracy) return null;
    final double limit = math.max(tolerance, fix.accuracy);
    final double? course = fix.speed >= _courseSpeed ? fix.heading : null;
    final double elapsed = _matchedAt == null
        ? 0
        : math.max(0, now.difference(_matchedAt!).inMilliseconds / 1000);
    final RouteMatch? match = _find(fix, limit, course, elapsed);
    return match == null
        ? _leave(fix, course, limit, elapsed, now)
        : _advance(match, fix, now);
  }

  RouteMatch? _find(GeoFix fix, double limit, double? course, double elapsed) {
    if (!_matched) {
      return line.nearest(
        fix.position,
        within: limit,
        // Nearly equal: the earlier stretch, as when leaving on a route that
        // comes back the same way.
        penalty: (RouteMatch match) =>
            _turnCost(match, course) + math.min(20, match.along / 1000),
      );
    }
    // Away for a while: it may join the route again anywhere ahead, but only
    // going the same way, not where it merely crosses it.
    final bool rejoining = _away >= 2;
    final double expected = _along + fix.speed * elapsed;
    final RouteMatch? match = line.nearest(
      fix.position,
      from: _along - _slack,
      to: !rejoining
          ? _along + _ahead + _topSpeed * elapsed
          : course == null
          ? _along + _ahead
          : double.infinity,
      within: limit,
      penalty: (RouteMatch match) =>
          _turnCost(match, course) +
          math.min(15, 0.05 * (match.along - expected).abs()),
    );
    if (match == null || !rejoining || course == null) return match;
    return _turn(match.heading, course) < 45 ? match : null;
  }

  TrackedFix _advance(RouteMatch match, GeoFix fix, DateTime now) {
    // Behind the last match is noise: the vehicle waits where it is.
    if (!_matched || match.along >= _along) {
      _along = match.along;
      _heading = match.heading;
    }
    _matched = true;
    _matchedAt = now;
    _slack = math.max(tolerance, fix.accuracy);
    _away = 0;
    _awaySince = null;
    return TrackedFix(
      position: line.pointAt(_along),
      heading: _heading,
      speed: fix.speed,
      along: _along,
      onRoute: true,
      offRoute: false,
      arrived: line.length - _along <= _arrival,
    );
  }

  TrackedFix _leave(
    GeoFix fix,
    double? course,
    double limit,
    double elapsed,
    DateTime now,
  ) {
    _away++;
    final DateTime since = _awaySince ??= now;
    _heading = course ?? (_matched ? _heading : fix.heading ?? _heading);
    return TrackedFix(
      position: fix.position,
      heading: _heading,
      speed: fix.speed,
      along: _along,
      onRoute: false,
      offRoute:
          _away >= _offRouteFixes && now.difference(since) >= _offRouteAfter,
      arrived: _atEnd(fix, limit, elapsed),
    );
  }

  /// Off the route but at its end: parked nearby, or gone past it between two
  /// fixes.
  bool _atEnd(GeoFix fix, double limit, double elapsed) {
    if (line.points.length < 2) return false;
    final double away = RouteLine.metres(fix.position, line.points.last);
    if (away <= _arrival) return true;
    final double reach = fix.speed * elapsed;
    return _matched &&
        line.length - _along <= reach &&
        away <= math.max(limit, reach - (line.length - _along));
  }

  /// Metres a stretch running another way counts as farther.
  static double _turnCost(RouteMatch match, double? course) {
    if (course == null) return 0;
    final double turn = _turn(match.heading, course);
    return turn > 90 ? 60 : turn / 90 * 20;
  }

  static double _turn(double a, double b) {
    final double turn = (a - b).abs() % 360;
    return turn > 180 ? 360 - turn : turn;
  }
}
