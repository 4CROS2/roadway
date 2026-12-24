import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/presentation/model/drive_scene_builder.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';

import 'drive_fakes.dart';

void main() {
  test('draws jams, tolls with their price and only visible reports', () {
    final RouteOption road = route(
      straight(1000),
      jams: const <RouteJam>[
        RouteJam(from: 2, to: 4, level: JamLevel.heavy),
        // Beyond the path: a mismatched answer must not crash the map.
        RouteJam(from: 8, to: 99, level: JamLevel.severe),
      ],
      tolls: <TollCharge>[
        TollCharge(
          name: 'Las Palmas',
          point: at(500, 5),
          price: Money.units(12900, 'COP', fractionDigits: 0),
        ),
        TollCharge(name: 'Otro', point: at(700)),
      ],
    );
    final DriveScene scene = DriveSceneBuilder.build(
      route: road,
      reports: RoadReports(
        visible: <RoadReport>[roadReport('a', at(300), confirmed: true)],
        toVerify: <RoadReport>[roadReport('b', at(400))],
      ),
      cameras: <SpeedCamera>[
        SpeedCamera(id: '1', point: at(600), speedLimit: 80),
      ],
    );

    expect(scene.jams.single.level, JamLevel.heavy);
    expect(scene.jams.single.points, road.path.sublist(2, 5));
    expect(scene.signs.map((DriveSign sign) => sign.id), <String>[
      'camera-1',
      'report-a',
    ]);
    expect(scene.signs.first.speedLimit, 80);
    expect(scene.tolls.map((DriveToll toll) => toll.price), <String>[
      r'$12.900',
      'Sin tarifa',
    ]);
    expect(scene.tolls.first.heading, closeTo(90, 0.01));
    expect(scene.precipitation, DrivePrecipitation.none);
  });
}
