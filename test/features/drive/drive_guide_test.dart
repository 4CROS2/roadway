import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/usecase/drive_guide.dart';
import 'package:roadway/src/features/drive/domain/usecase/report_questions.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';

import 'drive_fakes.dart';

void main() {
  DriveUpdate advance(
    DriveGuide guide,
    double east, {
    double speed = 15,
    int second = 0,
  }) => guide.advance(
    fix(east, speed: speed),
    start.add(Duration(seconds: second)),
  )!;

  group('progress', () {
    test('counts slow stretches for more of the time', () {
      // 1 km free and 1 km severe: 1000 + 4000 weighted metres in 10 min.
      final DriveGuide guide = DriveGuide(
        route(
          straight(2000),
          jams: const <RouteJam>[
            RouteJam(from: 10, to: 20, level: JamLevel.severe),
          ],
        ),
      );
      final DriveUpdate update = advance(guide, 1000);
      expect(update.progress.travelled.value, closeTo(1, 0.001));
      expect(update.progress.left.value, closeTo(1, 0.001));
      expect(update.progress.timeLeft.inSeconds, closeTo(480, 1));
      expect(update.progress.arrival, start.add(update.progress.timeLeft));
    });

    test('names the next toll until it is crossed', () {
      final TollCharge first = TollCharge(name: 'A', point: at(1000, 20));
      final TollCharge second = TollCharge(name: 'B', point: at(3000));
      final DriveGuide guide = DriveGuide(
        route(straight(4000), tolls: <TollCharge>[first, second]),
      );
      final DriveUpdate before = advance(guide, 900);
      expect(before.progress.nextToll, first);
      expect(before.progress.nextTollDistance!.value, closeTo(0.1, 0.001));
      expect(advance(guide, 1010, second: 7).progress.nextToll, second);
      expect(advance(guide, 3010, second: 140).progress.nextToll, isNull);
    });

    test('goes on counting on a new route', () {
      final DriveGuide old = DriveGuide(route(straight(4000)));
      advance(old, 1000);
      final DriveGuide next = DriveGuide(
        route(<GeoPoint>[at(1000), at(4000)]),
        previous: old,
      );
      final DriveUpdate update = advance(next, 1500);
      expect(update.progress.travelled.value, closeTo(1.5, 0.001));
      expect(update.progress.left.value, closeTo(2.5, 0.001));
    });

    test('ends at zero', () {
      final DriveUpdate update = advance(
        DriveGuide(route(straight(1000))),
        1030,
      );
      expect(update.arrived, isTrue);
      expect(update.progress.left, Kilometers.zero);
      expect(update.progress.timeLeft, Duration.zero);
    });
  });

  group('alert', () {
    final SpeedCamera camera = SpeedCamera(
      id: 'cam',
      point: at(2000, 15),
      speedLimit: 60,
    );

    DriveGuide guideWith(
      List<SpeedCamera> cameras, [
      RoadReports reports = const RoadReports(),
    ]) => DriveGuide(route(straight(6000)))..place(cameras, reports);

    test('warns some 20 s ahead, and stops once passed', () {
      final DriveGuide guide = guideWith(<SpeedCamera>[camera]);
      expect(advance(guide, 1400, speed: 25).alert, isNull);
      final DriveUpdate close = advance(guide, 1550, speed: 25, second: 6);
      expect(close.alert!.id, 'cam');
      expect(close.alert!.speedLimit, 60);
      expect(close.alert!.distance.value, closeTo(0.45, 0.001));
      expect(advance(guide, 2005, speed: 25, second: 24).alert, isNull);
    });

    test('braking does not take the warning away', () {
      final DriveGuide guide = guideWith(<SpeedCamera>[camera]);
      expect(advance(guide, 1200, speed: 45).alert, isNotNull);
      expect(advance(guide, 1230, speed: 5, second: 2).alert, isNotNull);
    });

    test('the nearest first, never unconfirmed nor on another road', () {
      final DriveGuide guide = guideWith(
        <SpeedCamera>[
          camera,
          SpeedCamera(id: 'other road', point: at(1750, 90)),
        ],
        RoadReports(
          visible: <RoadReport>[
            roadReport('seen', at(1900), confirmed: true),
            roadReport('rumour', at(1800)),
          ],
          toVerify: <RoadReport>[roadReport('pending', at(1780))],
        ),
      );
      expect(advance(guide, 1720).alert!.id, 'seen');
    });
  });

  group('same route', () {
    final DriveGuide guide = DriveGuide(route(straight(20000)));
    // Leaves the road for 3 km, 500 m to the north.
    final RouteOption detour = route(<GeoPoint>[
      at(0),
      at(5000),
      at(5000, 500),
      at(8000, 500),
      at(8000),
      at(20000),
    ]);
    final RouteOption refreshed = route(<GeoPoint>[
      at(40, 5),
      at(20000, 5),
    ], duration: const Duration(minutes: 14));

    test('is the one that follows the same road', () {
      expect(
        guide.sameRoute(<RouteOption>[detour, refreshed]),
        same(refreshed),
      );
    });

    test('is none when they all part', () {
      expect(guide.sameRoute(<RouteOption>[detour]), isNull);
    });
  });

  group('questions', () {
    final RoadReport pending = roadReport('p', at(1000));
    final RoadReport known = roadReport('k', at(1000), confirmed: true);

    test('asks once about an unconfirmed report close by', () {
      final ReportQuestions questions = ReportQuestions();
      RoadReport? ask(double east) => questions.next(
        position: at(east),
        reports: RoadReports(toVerify: <RoadReport>[pending]),
        passed: const <RoadReport>[],
      );
      expect(ask(800), isNull);
      expect(ask(900), pending);
      expect(ask(1400), pending);
      expect(ask(1510), isNull);
      expect(ask(1000), isNull);
    });

    test('never asks about the traveller\'s own', () {
      expect(
        ReportQuestions().next(
          position: at(1000),
          reports: RoadReports(
            toVerify: <RoadReport>[roadReport('m', at(1000), mine: true)],
          ),
          passed: const <RoadReport>[],
        ),
        isNull,
      );
    });

    test('a confirmed one counts as passed only after driving by it', () {
      final RoadReports reports = RoadReports(visible: <RoadReport>[known]);
      final DriveGuide guide = DriveGuide(route(straight(4000)))
        ..place(const <SpeedCamera>[], reports);
      expect(advance(guide, 950).passed, isEmpty);
      expect(advance(guide, 1020, second: 5).passed, <RoadReport>[known]);
      expect(advance(guide, 1600, second: 40).passed, isEmpty);

      final DriveGuide late = DriveGuide(route(straight(4000)))
        ..place(const <SpeedCamera>[], reports);
      expect(advance(late, 1100).passed, isEmpty);
    });
  });
}
