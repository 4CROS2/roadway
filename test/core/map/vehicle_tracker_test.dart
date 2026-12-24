import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_track.dart';
import 'package:roadway/src/core/ui/map/drive/vehicle_tracker.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';

const GeoPoint _start = GeoPoint(6.2, -75.57);

GeoPoint _move(GeoPoint from, double heading, double meters) =>
    MercatorPoint.fromGeo(from).travel(heading, meters).toGeo();

void _run(VehicleTracker tracker, double seconds, {double fps = 60}) {
  final int frames = (seconds * fps).round();
  for (int i = 0; i < frames; i++) {
    tracker.advance(1 / fps);
  }
}

void main() {
  // 500 m north, then 500 m east.
  final GeoPoint corner = _move(_start, 0, 500);
  final RouteTrack route = RouteTrack.tryParse(<GeoPoint>[
    _start,
    corner,
    _move(corner, 90, 500),
  ])!;

  DrivePose at(double along, double speed) => DrivePose(
    position: route.pointAt(along).toGeo(),
    heading: route.headingAt(along),
    speed: speed,
  );

  group('RouteTrack', () {
    test('measures and points along the route', () {
      expect(route.length, closeTo(1000, 1));
      expect(shortestTurn(0, route.headingAt(250)), closeTo(0, 0.1));
      expect(route.headingAt(750), closeTo(90, 0.1));
      expect(route.fractionAt(500), closeTo(0.5, 0.001));
      expect(route.fractionAt(0), 0);
      expect(route.fractionAt(route.length), 1);
    });

    test('projects onto the stretch running the right way', () {
      final RouteTrack thereAndBack = RouteTrack.tryParse(<GeoPoint>[
        _start,
        corner,
        _start,
      ])!;
      final MercatorPoint point = MercatorPoint.fromGeo(_move(_start, 0, 100));
      expect(thereAndBack.project(point, heading: 0).along, closeTo(100, 1));
      expect(thereAndBack.project(point, heading: 180).along, closeTo(900, 1));
    });

    test('needs a line', () {
      expect(RouteTrack.tryParse(const <GeoPoint>[]), isNull);
      expect(RouteTrack.tryParse(const <GeoPoint>[_start, _start]), isNull);
    });
  });

  group('VehicleTracker', () {
    test('moves evenly between fixes and turns with the road', () {
      final VehicleTracker tracker = VehicleTracker()..setRoute(route);
      double? last;
      for (int second = 0; second < 40; second++) {
        tracker.update(at(100 + second * 15, 15));
        for (int i = 0; i < 60; i++) {
          final double now = tracker.advance(1 / 60)!.along!;
          if (last != null) expect(now - last, closeTo(0.25, 0.02));
          last = now;
        }
      }
      expect(tracker.frame!.heading, closeTo(90, 0.5));
    });

    test('melts a wrong guess away without stepping', () {
      final VehicleTracker tracker = VehicleTracker()
        ..setRoute(route)
        ..update(at(100, 10));
      _run(tracker, 1);
      final double before = tracker.frame!.along!;
      tracker.update(at(130, 10));
      expect(tracker.advance(1 / 60)!.along! - before, lessThan(0.5));
      _run(tracker, 1.9);
      expect(tracker.frame!.along!, closeTo(149, 2));
    });

    test('waits instead of reversing when it braked early', () {
      final VehicleTracker tracker = VehicleTracker()
        ..setRoute(route)
        ..update(at(100, 15));
      _run(tracker, 1);
      tracker.update(at(108, 0));
      double last = tracker.frame!.along!;
      for (int i = 0; i < 300; i++) {
        final double now = tracker.advance(1 / 60)!.along!;
        expect(now, greaterThanOrEqualTo(last));
        last = now;
      }
      expect(tracker.isSettled, isTrue);
    });

    test('coasts to a stop without fixes', () {
      final VehicleTracker tracker = VehicleTracker()
        ..update(const DrivePose(position: _start, heading: 90, speed: 20));
      _run(tracker, 15);
      expect(tracker.isSettled, isTrue);
      expect(
        tracker.frame!.position.metersTo(MercatorPoint.fromGeo(_start)),
        closeTo(60, 1),
      );
    });

    test('glides over a short correction and snaps over a jump', () {
      final VehicleTracker tracker = VehicleTracker()
        ..update(const DrivePose(position: _start, heading: 0));
      expect(tracker.takeJump(), isFalse);

      tracker.update(DrivePose(position: _move(_start, 90, 50), heading: 0));
      expect(tracker.takeJump(), isFalse);
      expect(
        tracker
            .advance(1 / 60)!
            .position
            .metersTo(MercatorPoint.fromGeo(_start)),
        lessThan(1),
      );

      final GeoPoint far = _move(_start, 90, 5000);
      tracker.update(DrivePose(position: far, heading: 0));
      expect(tracker.takeJump(), isTrue);
      expect(tracker.takeJump(), isFalse);
      expect(
        tracker.frame!.position.metersTo(MercatorPoint.fromGeo(far)),
        lessThan(0.01),
      );
    });

    test('draws the same at any frame rate', () {
      MercatorPoint drive(double fps) {
        final VehicleTracker tracker = VehicleTracker()..setRoute(route);
        for (final double along in <double>[300, 318, 330, 352]) {
          tracker.update(at(along, 14));
          _run(tracker, 1, fps: fps);
        }
        return tracker.frame!.position;
      }

      expect(drive(120).metersTo(drive(30)), lessThan(0.1));
    });

    test('keeps its place when the route changes', () {
      final VehicleTracker tracker = VehicleTracker()
        ..setRoute(route)
        ..update(at(200, 10));
      _run(tracker, 0.5);
      final MercatorPoint before = tracker.frame!.position;
      tracker.setRoute(null);
      expect(tracker.advance(1 / 60)!.position.metersTo(before), lessThan(0.4));
    });
  });
}
