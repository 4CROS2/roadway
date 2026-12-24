import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_line.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_tracker.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';

import 'drive_fakes.dart';

/// Sends [fixes] a second apart (or [every]) and returns where each one ends.
List<TrackedFix?> drive(
  RouteTracker tracker,
  List<GeoFix> fixes, {
  Duration every = const Duration(seconds: 1),
  DateTime? from,
}) {
  DateTime now = from ?? start;
  return <TrackedFix?>[
    for (final GeoFix fix in fixes) tracker.track(fix, now = now.add(every)),
  ];
}

void main() {
  test('projects onto segments, not vertices', () {
    final RouteTracker tracker = RouteTracker(
      RouteLine(<GeoPoint>[at(0), at(4000)]),
    );
    final TrackedFix placed = drive(tracker, <GeoFix>[
      fix(1234, north: 20),
    ]).single!;
    expect(placed.along, closeTo(1234, 0.5));
    expect(placed.position.latitude, 0);
    expect(placed.heading, closeTo(90, 0.01));
    expect(placed.onRoute, isTrue);
  });

  test('noise behind the vehicle does not move it back', () {
    final RouteTracker tracker = RouteTracker(RouteLine(straight(4000)));
    final List<TrackedFix?> placed = drive(tracker, <GeoFix>[
      fix(500),
      fix(480),
      fix(515),
    ]);
    expect(placed[1]!.along, closeTo(500, 0.5));
    expect(placed[1]!.onRoute, isTrue);
    expect(placed[2]!.along, closeTo(515, 0.5));
  });

  test('an imprecise fix is ignored', () {
    final RouteTracker tracker = RouteTracker(RouteLine(straight(4000)));
    expect(drive(tracker, <GeoFix>[fix(500, accuracy: 400)]), <TrackedFix?>[
      null,
    ]);
  });

  group('a road driven both ways', () {
    // East 2 km and back beside it.
    final RouteLine line = RouteLine(<GeoPoint>[
      ...straight(2000),
      for (double x = 2000; x >= 0; x -= 100) at(x, 8),
    ]);

    test('starts on the stretch that runs the way it is going', () {
      expect(
        drive(RouteTracker(line), <GeoFix>[fix(1000, north: 4)]).single!.along,
        closeTo(1000, 1),
      );
      expect(
        drive(RouteTracker(line), <GeoFix>[
          fix(1000, north: 4, heading: 270),
        ]).single!.along,
        closeTo(3008, 1),
      );
    });

    test('goes there and back in order', () {
      final RouteTracker tracker = RouteTracker(line);
      final List<TrackedFix?> placed = drive(tracker, <GeoFix>[
        for (double x = 1500; x <= 2000; x += 20) fix(x, north: 7, speed: 20),
        for (double x = 1980; x >= 1500; x -= 20)
          fix(x, north: 1, speed: 20, heading: 270),
      ]);
      double last = 1500;
      for (final TrackedFix? p in placed) {
        expect(p!.onRoute, isTrue);
        expect(p.along - last, inInclusiveRange(0, 60));
        last = p.along;
      }
      expect(last, closeTo(2508, 1));
    });
  });

  test('leaves the route after several fixes and seconds away', () {
    final RouteTracker tracker = RouteTracker(RouteLine(straight(4000)));
    final List<TrackedFix?> placed = drive(tracker, <GeoFix>[
      fix(500),
      for (int i = 1; i <= 6; i++) fix(500, north: 60.0 + i * 15, heading: 0),
    ]);
    expect(placed[1]!.onRoute, isFalse);
    expect(placed[1]!.position, at(500, 75));
    expect(placed.map((TrackedFix? p) => p!.offRoute), <bool>[
      false,
      false,
      false,
      false,
      false,
      true,
      true,
    ]);
  });

  test('one stray fix is not leaving', () {
    final RouteTracker tracker = RouteTracker(RouteLine(straight(4000)));
    final List<TrackedFix?> placed = drive(tracker, <GeoFix>[
      fix(500),
      fix(515, north: 90),
      fix(530),
    ], every: const Duration(seconds: 5));
    expect(placed.any((TrackedFix? p) => p!.offRoute), isFalse);
    expect(placed.last!.onRoute, isTrue);
  });

  test('joins the route again ahead, but not where it only crosses it', () {
    final RouteTracker tracker = RouteTracker(RouteLine(straight(9000)));
    drive(tracker, <GeoFix>[
      fix(500),
      for (int i = 0; i < 5; i++) fix(600, north: 300, heading: 0),
    ]);
    final DateTime later = start.add(const Duration(minutes: 3));
    expect(
      drive(tracker, <GeoFix>[
        fix(5000, heading: 0),
      ], from: later).single!.onRoute,
      isFalse,
    );
    final TrackedFix joined = drive(tracker, <GeoFix>[
      fix(6000, north: 10),
    ], from: later).single!;
    expect(joined.onRoute, isTrue);
    expect(joined.along, closeTo(6000, 1));
  });

  test('finds itself after a tunnel', () {
    final RouteTracker tracker = RouteTracker(RouteLine(straight(9000)));
    drive(tracker, <GeoFix>[fix(500)]);
    final TrackedFix out = drive(tracker, <GeoFix>[
      fix(5000),
    ], from: start.add(const Duration(minutes: 4))).single!;
    expect(out.along, closeTo(5000, 1));
  });

  test('arrives near the end, or past it between two fixes', () {
    final RouteTracker near = RouteTracker(RouteLine(straight(1000)));
    final List<TrackedFix?> placed = drive(near, <GeoFix>[fix(900), fix(945)]);
    expect(placed.first!.arrived, isFalse);
    expect(placed.last!.arrived, isTrue);

    final RouteTracker past = RouteTracker(RouteLine(straight(1000)));
    final List<TrackedFix?> gone = drive(past, <GeoFix>[
      fix(900, speed: 30),
      fix(1090, speed: 30),
    ], every: const Duration(seconds: 7));
    expect(gone.last!.arrived, isTrue);
  });

  test('a long route is placed without measuring all of it', () {
    final RouteTracker tracker = RouteTracker(
      RouteLine(straight(500000, step: 25)),
    );
    final Stopwatch watch = Stopwatch()..start();
    final List<TrackedFix?> placed = drive(tracker, <GeoFix>[
      for (int i = 0; i < 2000; i++) fix(100000.0 + i * 15),
    ]);
    expect(placed.last!.along, closeTo(129985, 1));
    // Measuring its 20,000 segments each time would take far longer.
    expect(watch.elapsedMilliseconds, lessThan(500));
  });

  test('a route without points never matches nor arrives', () {
    final TrackedFix placed = drive(
      RouteTracker(RouteLine(const <GeoPoint>[])),
      <GeoFix>[fix(0)],
    ).single!;
    expect(placed.onRoute, isFalse);
    expect(placed.arrived, isFalse);
  });
}
