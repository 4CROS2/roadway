import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive/camera_frame.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/drive_camera_rig.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_framing.dart';
import 'package:roadway/src/core/ui/map/drive/vehicle_tracker.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';

const Size _screen = Size(390, 844);
const EdgeInsets _panels = EdgeInsets.only(top: 140, bottom: 200);
final MercatorPoint _here = MercatorPoint.fromGeo(const GeoPoint(6.2, -75.57));

VehicleFrame _vehicle({
  double heading = 0,
  double speed = 0,
  MercatorPoint? position,
}) => VehicleFrame(position: position ?? _here, heading: heading, speed: speed);

DriveCameraRig _rig() => DriveCameraRig()
  ..layout(_screen, _panels)
  ..chase();

CameraFrame _run(
  DriveCameraRig rig,
  VehicleFrame vehicle,
  double seconds, {
  double fps = 60,
  void Function(CameraFrame frame)? onFrame,
}) {
  late CameraFrame frame;
  for (int i = 0; i < (seconds * fps).round(); i++) {
    frame = rig.advance(1 / fps, vehicle: vehicle)!;
    onFrame?.call(frame);
  }
  return frame;
}

void main() {
  group('CriticalSpring', () {
    test('converges without overshooting', () {
      final CriticalSpring spring = CriticalSpring();
      double last = 0;
      for (int i = 0; i < 300; i++) {
        spring.step(10, 1 / 60, 3);
        expect(spring.value, inInclusiveRange(last, 10));
        last = spring.value;
      }
      expect(spring.value, closeTo(10, 0.001));
    });

    test('does not depend on the frame rate', () {
      final CriticalSpring slow = CriticalSpring();
      final CriticalSpring fast = CriticalSpring();
      for (int i = 0; i < 24; i++) {
        slow.step(5, 1 / 24, 3);
      }
      for (int i = 0; i < 120; i++) {
        fast.step(5, 1 / 120, 3);
      }
      expect(slow.value, closeTo(fast.value, 1e-9));
      expect(slow.velocity, closeTo(fast.velocity, 1e-9));
    });

    test('turns the short way round', () {
      expect(shortestTurn(350, 10), 20);
      expect(shortestTurn(10, 350), -20);
      final CriticalSpring spring = CriticalSpring(350);
      for (int i = 0; i < 300; i++) {
        spring.stepAngle(10, 1 / 60, 3);
        expect(spring.value, inInclusiveRange(350, 370));
      }
      expect(wrapDegrees(spring.value), closeTo(10, 0.01));
    });
  });

  group('DriveCameraRig', () {
    test('starts on the vehicle, tilted, with room above it', () {
      final CameraFrame frame = _rig().advance(
        1 / 60,
        vehicle: _vehicle(heading: 40),
      )!;
      expect(frame.center.metersTo(_here), lessThan(0.01));
      expect(frame.bearing, closeTo(40, 0.01));
      expect(frame.pitch, inInclusiveRange(70, 75));
      final double height =
          (frame.padding.top + _screen.height - frame.padding.bottom) / 2;
      final double free = _screen.height - _panels.vertical;
      expect((height - _panels.top) / free, greaterThan(2 / 3));
    });

    test('has nothing to show without a vehicle', () {
      expect(_rig().advance(1 / 60), isNull);
    });

    test('crosses north the short way, without overshooting', () {
      final DriveCameraRig rig = _rig();
      _run(rig, _vehicle(heading: 350), 0.1);
      final CameraFrame end = _run(
        rig,
        _vehicle(heading: 20),
        5,
        onFrame: (CameraFrame frame) => expect(
          shortestTurn(350, frame.bearing),
          inInclusiveRange(-0.001, 30.001),
        ),
      );
      expect(end.bearing, closeTo(20, 0.05));
    });

    test('changes mode in one glide', () {
      final DriveCameraRig rig = _rig();
      double last = _run(rig, _vehicle(), 1).pitch;
      rig.setMode(DriveCameraMode.overhead);
      final CameraFrame end = _run(
        rig,
        _vehicle(),
        5,
        onFrame: (CameraFrame frame) {
          expect(frame.pitch, lessThanOrEqualTo(last));
          expect(last - frame.pitch, lessThan(2));
          expect(frame.center.metersTo(_here), lessThan(0.01));
          last = frame.pitch;
        },
      );
      expect(end.pitch, closeTo(0, 0.05));
      expect(rig.isSettled, isTrue);
    });

    test('changes mode at once with reduced motion', () {
      final DriveCameraRig rig = _rig();
      _run(rig, _vehicle(), 1);
      rig.setMode(DriveCameraMode.overhead);
      final CameraFrame frame = rig.advance(
        1 / 60,
        vehicle: _vehicle(),
        instant: true,
      )!;
      expect(frame.pitch, 0);
    });

    test('glides back from where the traveller left it', () {
      final DriveCameraRig rig = _rig();
      _run(rig, _vehicle(), 1);
      rig
        ..adopt(
          CameraFrame(
            center: _here.travel(90, 400),
            zoom: 17.5,
            bearing: 120,
            pitch: 30,
          ),
        )
        ..chase();
      double distance = 400;
      final CameraFrame end = _run(
        rig,
        _vehicle(),
        6,
        onFrame: (CameraFrame frame) {
          final double now = frame.center.metersTo(_here);
          expect(now, lessThanOrEqualTo(distance + 0.01));
          expect(distance - now, lessThan(15));
          distance = now;
        },
      );
      expect(end.center.metersTo(_here), lessThan(0.05));
      expect(rig.isSettled, isTrue);
    });

    test('keeps the vehicle on screen coming down from the overview', () {
      final DriveCameraRig rig = _rig()
        ..hold(
          CameraFrame(
            center: _here.travel(0, 60000),
            zoom: 8.5,
            pitch: 45,
            padding: _panels,
          ),
        );
      _run(rig, _vehicle(), 1);
      rig.chase();
      _run(
        rig,
        _vehicle(),
        8,
        onFrame: (CameraFrame frame) {
          final double pixels =
              frame.center.metersTo(_here) /
              (MercatorPoint.unitsPerPixel(frame.zoom) * _here.metersPerUnit);
          expect(pixels, lessThan(400));
        },
      );
      expect(rig.isSettled, isTrue);
    });

    test('follows the same path at any frame rate', () {
      CameraFrame drive(double fps) {
        final DriveCameraRig rig = _rig();
        _run(rig, _vehicle(), 0.5, fps: fps);
        rig.setMode(DriveCameraMode.overhead);
        return _run(rig, _vehicle(heading: 90, speed: 20), 0.5, fps: fps);
      }

      final CameraFrame slow = drive(30);
      final CameraFrame fast = drive(120);
      expect(slow.zoom, closeTo(fast.zoom, 1e-6));
      expect(slow.pitch, closeTo(fast.pitch, 1e-6));
      expect(slow.bearing, closeTo(fast.bearing, 1e-6));
    });

    test('pulls back at speed', () {
      final DriveCameraRig rig = _rig();
      final double still = _run(rig, _vehicle(), 1).zoom;
      final double fast = _run(rig, _vehicle(speed: 30), 10).zoom;
      expect(fast, lessThan(still - 1));
    });

    test('snaps when told the vehicle jumped', () {
      final DriveCameraRig rig = _rig();
      _run(rig, _vehicle(), 1);
      rig.snap();
      final MercatorPoint far = _here.travel(90, 5000);
      final CameraFrame frame = rig.advance(
        1 / 60,
        vehicle: _vehicle(heading: 180, position: far),
      )!;
      expect(frame.center.metersTo(far), lessThan(0.01));
      expect(frame.bearing, closeTo(180, 0.01));
    });

    test('adds the gyroscope and takes it out again when adopting', () {
      final DriveCameraRig rig = _rig();
      _run(rig, _vehicle(), 1);
      CameraFrame look() =>
          rig.advance(1 / 60, vehicle: _vehicle(), yaw: 30, pitch: 5)!;
      final CameraFrame turned = look();
      expect(turned.bearing, closeTo(30, 0.1));
      rig
        ..adopt(turned, yaw: 30, pitch: 5)
        ..chase();
      final CameraFrame again = look();
      expect(again.bearing, closeTo(turned.bearing, 0.1));
      expect(again.pitch, closeTo(turned.pitch, 0.1));
    });
  });

  group('RouteFraming', () {
    const List<GeoPoint> route = <GeoPoint>[
      GeoPoint(6.24, -75.58),
      GeoPoint(5.6, -75.8),
      GeoPoint(4.7, -74.07),
    ];

    test('matches the flat fit when it looks straight down', () {
      final CameraFrame frame = RouteFraming.fit(
        route,
        size: _screen,
        padding: _panels,
      );
      final MapViewport flat = MapViewport.fit(
        route,
        _screen,
        padding: _panels,
      );
      expect(frame.zoom, closeTo(flat.zoom, 0.01));
    });

    test('fits one point and a tilted route', () {
      expect(
        RouteFraming.fit(
          const <GeoPoint>[GeoPoint(6.24, -75.58)],
          size: _screen,
          padding: _panels,
          pitch: 45,
        ).zoom,
        closeTo(16, 0.01),
      );
      final CameraFrame frame = RouteFraming.fit(
        route,
        size: _screen,
        padding: _panels,
        pitch: 45,
      );
      expect(frame.zoom, inInclusiveRange(6, 9));
      expect(frame.center.toGeo().latitude, inInclusiveRange(4.7, 6.24));
    });
  });
}
