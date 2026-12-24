import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/geo/polyline_codec.dart';
import 'package:roadway/src/features/drive/data/repository/roadway_api_drive_repository.dart';
import 'package:roadway/src/features/drive/data/source/polyline_encoder.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_repository.dart';

const Map<String, Object?> reportJson = <String, Object?>{
  'id': 'r1',
  'kind': 'landslide',
  'point': <String, Object?>{'lat': 6.2, 'lon': -75.5},
  'heading': 90,
  'status': 'confirmed',
  'confirmations': 3,
  'mine': false,
  'created_at': '2026-12-24T13:00:00Z',
  'expires_at': '2026-12-24T15:00:00Z',
};

const GeoPoint here = GeoPoint(6.2, -75.5);

void main() {
  group('polyline', () {
    test('encodes the reference line', () {
      expect(
        encodePolyline(const <GeoPoint>[
          GeoPoint(38.5, -120.2),
          GeoPoint(40.7, -120.95),
          GeoPoint(43.252, -126.453),
        ]),
        '_izlhA~rlgdF_{geC~ywl@_kwzCn`{nI',
      );
    });

    test('is the inverse of the decoder', () {
      const List<GeoPoint> points = <GeoPoint>[
        GeoPoint(6.244203, -75.581212),
        GeoPoint(6.244203, -75.581212),
        GeoPoint(-0.000001, 0.000001),
      ];
      final List<GeoPoint> decoded = decodePolyline(encodePolyline(points));
      expect(decoded, hasLength(3));
      for (int i = 0; i < 3; i++) {
        expect(decoded[i].latitude, closeTo(points[i].latitude, 1e-9));
        expect(decoded[i].longitude, closeTo(points[i].longitude, 1e-9));
      }
    });
  });

  group('box', () {
    test('covers the route ahead', () {
      final Map<String, String> box = RoadwayApiDriveRepository.reportsQuery(
        const <GeoPoint>[GeoPoint(6.2, -75.6), GeoPoint(6.5, -75.1)],
        const GeoPoint(6.2, -75.6),
      );
      expect(box['south'], '6.18000');
      expect(box['north'], '6.52000');
      expect(box['west'], '-75.62000');
      expect(box['east'], '-75.08000');
      expect(box['lat'], '6.200000');
    });

    test('never goes over what the API accepts', () {
      final Map<String, String> box = RoadwayApiDriveRepository.reportsQuery(
        const <GeoPoint>[GeoPoint(-10, -82), GeoPoint(12, -60)],
        const GeoPoint(4.6, -74.1),
      );
      double side(String key) => double.parse(box[key]!);
      expect(side('north') - side('south'), lessThan(12));
      expect(side('east') - side('west'), lessThan(12));
      expect(side('south'), lessThan(4.6));
      expect(side('north'), greaterThan(4.6));
    });
  });

  test('tells failures apart', () {
    DriveFailureReason reason(int status, [String body = '']) =>
        RoadwayApiDriveRepository.failureOf(status, body).reason;
    expect(reason(404, '404 page not found'), DriveFailureReason.disabled);
    expect(
      reason(503, '{"code":"reports_disabled"}'),
      DriveFailureReason.disabled,
    );
    expect(reason(503), DriveFailureReason.unavailable);
    expect(reason(429), DriveFailureReason.limitReached);
    expect(reason(422, '{"code":"too_far"}'), DriveFailureReason.tooFar);
    expect(reason(422), DriveFailureReason.unavailable);
  });

  group('requests', () {
    late HttpServer server;
    late RoadwayApiDriveRepository repository;
    late List<(String, Object?)> requests;
    late int status;
    late List<Object?> answers;

    setUp(() async {
      requests = <(String, Object?)>[];
      status = 200;
      answers = <Object?>[];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((HttpRequest request) async {
        expect(request.headers.value('authorization'), 'Bearer jwt');
        final String body = await utf8.decoder.bind(request).join();
        requests.add((
          '${request.method} ${request.uri.path}',
          body.isEmpty ? request.uri.queryParameters : jsonDecode(body),
        ));
        request.response.statusCode = status;
        request.response.write(
          jsonEncode(answers.isEmpty ? null : answers.removeAt(0)),
        );
        await request.response.close();
      });
      repository = RoadwayApiDriveRepository(
        baseUrl: 'http://127.0.0.1:${server.port}',
        token: () async => 'jwt',
      );
    });

    tearDown(() => server.close(force: true));

    test('reads the reports of the box', () async {
      answers.add(<String, Object?>{
        'data': <String, Object?>{
          'visible': <Object?>[reportJson],
          'to_verify': <Object?>[
            <String, Object?>{...reportJson, 'id': 'r2', 'status': 'pending'},
          ],
          'truncated': false,
        },
      });
      final RoadReports reports = await repository.reports(
        area: const <GeoPoint>[here],
        position: here,
      );
      expect(reports.visible.single.kind, RoadSignKind.landslide);
      expect(reports.visible.single.confirmed, isTrue);
      expect(reports.visible.single.confirmations, 3);
      expect(reports.visible.single.expiresAt, DateTime.utc(2026, 12, 24, 15));
      expect(reports.toVerify.single.id, 'r2');
      expect(reports.toVerify.single.confirmed, isFalse);
      expect(requests, hasLength(1));
    });

    test('asks for a smaller box when there are too many', () async {
      Map<String, Object?> board(List<Object?> visible, bool truncated) =>
          <String, Object?>{
            'data': <String, Object?>{
              'visible': visible,
              'to_verify': const <Object?>[],
              'truncated': truncated,
            },
          };
      answers
        ..add(board(const <Object?>[], true))
        ..add(board(const <Object?>[reportJson], true));
      final RoadReports reports = await repository.reports(
        area: const <GeoPoint>[here, GeoPoint(10, -75.5)],
        position: here,
      );
      expect(reports.visible, hasLength(1));
      expect(
        requests.map(
          ((String, Object?) r) => (r.$2! as Map<String, Object?>)['north'],
        ),
        <String>['10.02000', '6.70000'],
      );
    });

    test('sends a report', () async {
      status = 201;
      answers.add(<String, Object?>{'data': reportJson});
      await repository.report(RoadSignKind.stopAndGo, here, heading: 90);
      expect(requests.single.$1, 'POST /api/reports');
      expect(requests.single.$2, <String, Object?>{
        'kind': 'stop_and_go',
        'point': <String, Object?>{'lat': 6.2, 'lon': -75.5},
        'heading': 90,
      });
    });

    test('a vote on a report already gone is not a failure', () async {
      status = 404;
      answers.add(<String, Object?>{'error': 'report not found'});
      expect(
        await repository.vote('r1', present: false, position: here),
        isNull,
      );
      expect(requests.single.$1, 'POST /api/reports/r1/votes');
    });

    test('reads the cameras along the route', () async {
      answers.add(<String, Object?>{
        'data': <Object?>[
          <String, Object?>{
            'id': 'osm-1',
            'point': <String, Object?>{'lat': 6.2, 'lon': -75.5},
            'speed_limit': 80,
          },
          <String, Object?>{
            'id': 'osm-2',
            'point': <String, Object?>{'lat': 6.3, 'lon': -75.5},
          },
        ],
      });
      final List<SpeedCamera> cameras = await repository.camerasAlong(
        const <GeoPoint>[here, GeoPoint(6.3, -75.5)],
      );
      expect(cameras.map((SpeedCamera camera) => camera.speedLimit), <int?>[
        80,
        null,
      ]);
    });

    test('an unexpected answer is a DriveFailure', () async {
      answers.add(<Object?>['nope']);
      await expectLater(
        repository.camerasAlong(const <GeoPoint>[here]),
        throwsA(isA<DriveFailure>()),
      );
    });
  });
}
