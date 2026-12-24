import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/features/drive/domain/entity/drive_progress.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_likeness.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_line.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_timeline.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_tracker.dart';
import 'package:roadway/src/features/drive/domain/usecase/sign_watch.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';

/// What a fix changes in the drive.
final class DriveUpdate {
  const DriveUpdate({
    required this.pose,
    required this.progress,
    required this.onRoute,
    required this.offRoute,
    required this.arrived,
    this.alert,
    this.passed = const <RoadReport>[],
  });

  final DrivePose pose;
  final DriveProgress progress;
  final DriveAlert? alert;

  /// Other travellers' reports just left behind.
  final List<RoadReport> passed;
  final bool onRoute;

  /// Away from the route for good: it needs another one.
  final bool offRoute;
  final bool arrived;
}

/// Guides a vehicle along one [route]: where it is on it, what is left and
/// what comes next. Replacing the route takes a new guide.
final class DriveGuide {
  /// Pass the guide this one replaces as [previous], to keep counting the
  /// distance travelled.
  DriveGuide(this.route, {DriveGuide? previous})
    : _before = previous?._travelled ?? 0,
      _line = RouteLine(route.path) {
    _tracker = RouteTracker(_line);
    _timeline = RouteTimeline(
      _line,
      duration: route.duration,
      jams: route.jams,
    );
    _signs = SignWatch(_line);
    if (previous != null) _signs.inherit(previous._signs);
    _tolls = _placeTolls();
  }

  /// Tolls farther from the route than this, in metres, are not on it.
  static const double _tollReach = 200;

  /// The least likeness of two answers for the same route.
  static const double _sameRoute = 0.95;

  final RouteOption route;

  /// Metres travelled on the routes before this one.
  final double _before;
  final RouteLine _line;
  late final RouteTracker _tracker;
  late final RouteTimeline _timeline;
  late final SignWatch _signs;
  late final List<({TollCharge toll, double along})> _tolls;
  double? _joined;

  double get _travelled => _before + _tracker.along;

  /// The rest of the route.
  List<GeoPoint> get ahead => _line.ahead(_tracker.along);

  void place(List<SpeedCamera> cameras, RoadReports reports) =>
      _signs.place(cameras, reports);

  /// Moves the vehicle to [fix], received at [now]. Null when the fix is too
  /// imprecise to use.
  DriveUpdate? advance(GeoFix fix, DateTime now) {
    final TrackedFix? tracked = _tracker.track(fix, now);
    if (tracked == null) return null;
    if (tracked.onRoute) _joined ??= tracked.along;
    final double? joined = _joined;
    return DriveUpdate(
      pose: DrivePose(
        position: tracked.position,
        heading: tracked.heading,
        speed: tracked.speed,
      ),
      progress: _progress(now),
      alert: joined != null && !tracked.offRoute && !tracked.arrived
          ? _signs.alert(tracked.along, tracked.speed)
          : null,
      passed: joined == null
          ? const <RoadReport>[]
          : _signs.passed(tracked.along, joined: joined),
      onRoute: tracked.onRoute,
      offRoute: tracked.offRoute,
      arrived: tracked.arrived,
    );
  }

  /// The one of [options] that is this same route from here on, if any.
  RouteOption? sameRoute(List<RouteOption> options) {
    final RouteLine rest = RouteLine(ahead);
    RouteOption? same;
    double best = _sameRoute;
    for (final RouteOption option in options) {
      final double likeness = routeLikeness(rest, RouteLine(option.path));
      if (likeness < best || (same != null && likeness == best)) continue;
      same = option;
      best = likeness;
    }
    return same;
  }

  DriveProgress _progress(DateTime now) {
    final double along = _tracker.along;
    final Duration left = _timeline.left(along);
    final ({TollCharge toll, double along})? next = _tolls
        .where((({TollCharge toll, double along}) t) => t.along > along)
        .firstOrNull;
    return DriveProgress(
      travelled: Kilometers(_travelled / 1000),
      left: Kilometers((_line.length - along) / 1000),
      timeLeft: left,
      arrival: now.add(left),
      nextToll: next?.toll,
      nextTollDistance: next == null
          ? null
          : Kilometers((next.along - along) / 1000),
    );
  }

  /// The tolls come in the order they are crossed.
  List<({TollCharge toll, double along})> _placeTolls() {
    final List<({TollCharge toll, double along})> placed =
        <({TollCharge toll, double along})>[];
    double from = 0;
    for (final TollCharge toll in route.tolls) {
      final RouteMatch? match = _line
          .passes(toll.point, within: _tollReach)
          .where((RouteMatch match) => match.along >= from)
          .firstOrNull;
      if (match == null) continue;
      placed.add((toll: toll, along: match.along));
      from = match.along;
    }
    return placed;
  }
}
