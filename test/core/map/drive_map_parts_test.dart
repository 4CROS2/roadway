import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive/call_gate.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/drive_geo_json.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_track.dart';
import 'package:roadway/src/core/ui/map/drive/sign_views.dart';
import 'package:roadway/src/core/ui/map/drive_map.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';

const DriveMapColors _colors = DriveMapColors(
  route: Color(0xFF2458D8),
  casing: Color(0xFFFFFFFF),
  moderate: Color(0xFFFFA000),
  heavy: Color(0xFFE53935),
  severe: Color(0xFF8E0000),
  label: Color(0xFF000000),
  labelHalo: Color(0xFFFFFFFF),
  sky: Color(0xFFE3EDF6),
  skyHigh: Color(0xFF7DB0EA),
  space: Color(0xFF9CC6F2),
);

// Straight north.
const List<GeoPoint> _route = <GeoPoint>[
  GeoPoint(6.2, -75.57),
  GeoPoint(6.21, -75.57),
];

void main() {
  test(
    'CallGate skips calls while one is going, and survives errors',
    () async {
      final CallGate gate = CallGate();
      final Completer<void> first = Completer<void>();
      Object? error;
      int calls = 0;
      expect(
        gate.run(() {
          calls++;
          return first.future;
        }, onError: (Object e) => error = e),
        isTrue,
      );
      expect(gate.run(() async => calls++), isFalse);
      first.completeError('lost');
      await pumpEventQueue();
      expect(error, 'lost');
      expect(gate.run(() async => calls++), isTrue);
      expect(calls, 2);
    },
  );

  group('PlantedSign', () {
    PlantedSign plant(GeoPoint point) => PlantedSign.beside(
      RouteTrack.tryParse(_route),
      DriveSign(id: 'a', kind: RoadSignKind.police, point: point),
    );

    test('faces traffic from the right shoulder', () {
      final PlantedSign sign = plant(const GeoPoint(6.205, -75.57));
      expect(sign.facing, closeTo(180, 0.1));
      final MercatorPoint road = MercatorPoint.fromGeo(
        const GeoPoint(6.205, -75.57),
      );
      expect(road.metersTo(sign.position), closeTo(7, 0.1));
      expect(road.headingTo(sign.position), closeTo(90, 1));
    });

    test('stays put when it already stands beside the road', () {
      const GeoPoint aside = GeoPoint(6.205, -75.5698);
      expect(plant(aside).position.toGeo().longitude, closeTo(-75.5698, 1e-9));
    });

    test('shows its face to traffic and turns against the camera', () {
      final PlantedSign sign = plant(const GeoPoint(6.205, -75.57));
      expect(sign.turnTo(0), isTrue);
      expect(sign.view, 0);
      expect(sign.turnTo(90), isTrue);
      expect(sign.view, 18);
      expect(sign.turnTo(180), isTrue);
      expect(sign.view, 12);
    });

    test('does not flicker between two views', () {
      final PlantedSign sign = plant(const GeoPoint(6.205, -75.57))..turnTo(0);
      expect(sign.turnTo(8), isFalse);
      expect(sign.turnTo(9.5), isTrue);
      expect(sign.turnTo(7), isFalse);
      expect(sign.view, 23);
    });
  });

  group('DriveGeoJson', () {
    test('colors the jams and leaves free flow out', () {
      final Object? json = jsonDecode(
        DriveGeoJson.jams(const <JamStretch>[
          JamStretch(points: _route, level: JamLevel.free),
          JamStretch(points: _route, level: JamLevel.severe),
        ], _colors),
      );
      expect(json, <String, Object>{
        'type': 'FeatureCollection',
        'features': <Object>[
          <String, Object>{
            'type': 'Feature',
            'properties': <String, Object>{'color': 'rgba(142, 0, 0, 1.000)'},
            'geometry': <String, Object>{
              'type': 'LineString',
              'coordinates': <Object>[
                <double>[-75.57, 6.2],
                <double>[-75.57, 6.21],
              ],
            },
          },
        ],
      });
    });

    test('turns models from east to their heading', () {
      final Object? json = jsonDecode(
        DriveGeoJson.modelPlaces(const <PlacedModel>[
          (
            id: 'car',
            uri: 'file:///car.glb',
            point: GeoPoint(6.2, -75.57),
            heading: 0,
          ),
        ]),
      );
      expect(json, <String, Object>{
        'models': <String, Object>{
          'car': <String, Object>{
            'uri': 'file:///car.glb',
            'position': <double>[-75.57, 6.2],
            'orientation': <num>[0, 0, 270],
          },
        },
      });
    });
  });

  test('MercatorPoint goes back and forth', () {
    final MercatorPoint point = MercatorPoint.fromGeo(_route.first);
    expect(point.toGeo().latitude, closeTo(6.2, 1e-9));
    expect(point.toGeo().longitude, closeTo(-75.57, 1e-9));
    final MercatorPoint moved = point.travel(120, 1000);
    expect(point.metersTo(moved), closeTo(1000, 0.5));
    expect(shortestTurn(point.headingTo(moved), 120).abs(), lessThan(0.01));
  });

  testWidgets('DriveMap shows a quiet placeholder without a token', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<DrivePose?> pose = ValueNotifier<DrivePose?>(null);
    addTearDown(pose.dispose);
    Widget map(DriveScene scene, {bool gyroscope = false}) => MaterialApp(
      home: DriveMap(
        scene: scene,
        pose: pose,
        colors: _colors,
        gyroscope: gyroscope,
      ),
    );

    await tester.pumpWidget(map(const DriveScene(route: <GeoPoint>[])));
    await tester.pumpWidget(
      map(const DriveScene(route: _route), gyroscope: true),
    );
    pose.value = DrivePose(position: _route.first, heading: 0, speed: 10);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  }, skip: Environment().mapboxAccessToken.isNotEmpty);
}
