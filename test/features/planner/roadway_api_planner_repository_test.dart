import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/planner/data/repository/roadway_api_planner_repository.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';

import 'planner_fakes.dart';

const String planJson = '''
{"data": {
  "outbound": {
    "origin": {"lat": 6.2442, "lon": -75.5812},
    "destination": {"lat": 6.233, "lon": -75.158},
    "departure": "2026-12-24T13:00:00Z",
    "options": [{
      "summary": "Autopista Medellín - Bogotá",
      "geometry": "_izlhA~rlgdF_{geC~ywl@_kwzCn`{nI",
      "distance_m": 79000, "duration_s": 7260, "typical_s": 6600, "delay_s": 660,
      "traffic": "moderate", "arrival": "2026-12-24T15:01:00Z",
      "energy": {"amount": 5.1, "unit": "L", "cost": 21600, "stops": 0},
      "tolls": [
        {"name": "Peaje Las Palmas", "point": {"lat": 6.2, "lon": -75.5}, "price": 12300},
        {"name": "Peaje desconocido", "point": {"lat": 6.21, "lon": -75.4}, "price": null}
      ],
      "tolls_total": 12300, "tolls_unpriced": 1, "cost": 33900,
      "weather": [{"point": {"lat": 6.24, "lon": -75.58}, "eta": "2026-12-24T13:00:00Z",
        "condition": "rain", "description": "Lluvia", "temperature_c": 19.5,
        "precipitation_chance": 70, "is_day": true}],
      "alerts": [{"kind": "rain", "severity": "warning", "from": "2026-12-24T14:00:00Z", "message": "Lluvia fuerte"}],
      "fastest": true, "cheapest": false
    }]
  },
  "return": null,
  "currency": "COP",
  "weather_from": null,
  "sources": ["Rutas y tráfico: Mapbox", "Peajes, INVÍAS, datos.gov.co (68qj-5xux), CC BY-SA 4.0"]
}}
''';

void main() {
  test('reads a plan', () {
    final TripPlan plan = RoadwayApiPlannerRepository.parsePlan(
      jsonDecode(planJson),
    );
    final RouteOption option = plan.outbound.options.single;

    expect(plan.inbound, isNull);
    expect(plan.sources, hasLength(2));
    expect(option.path, hasLength(3));
    expect(option.path.first.latitude, closeTo(38.5, 1e-6));
    expect(option.distance.value, 79);
    expect(option.duration, const Duration(minutes: 121));
    expect(option.delay, const Duration(minutes: 11));
    expect(option.traffic, TrafficLevel.moderate);
    expect(
      option.tolls.first.price,
      Money.units(12300, 'COP', fractionDigits: 0),
    );
    expect(option.tolls.last.price, isNull);
    expect(option.tollsUnpriced, 1);
    expect(option.cost.units, 33900);
    expect(option.weather!.single.condition, SkyCondition.rain);
    expect(option.weather!.single.precipitationChance, 70);
    expect(option.alerts.single.warning, isTrue);
    expect(option.fastest, isTrue);
  });

  test('reads places', () {
    final List<PlannerPlace> places = RoadwayApiPlannerRepository.parsePlaces(
      jsonDecode(
        '{"data": [{"id": "1", "name": "Guatapé", "place": "Antioquia", '
        '"point": {"lat": 6.233, "lon": -75.158}, "kind": "place"}]}',
      ),
    );
    expect(places.single.name, 'Guatapé');
    expect(places.single.area, 'Antioquia');
    expect(places.single.point, const GeoPoint(6.233, -75.158));
  });

  test('sends the vehicle and dates, not prices', () {
    final Map<String, Object?> body =
        RoadwayApiPlannerRepository.encodePlanRequest(
          TripPlanRequest(
            origin: medellin,
            destination: guatape,
            vehicle: qashqai,
            departure: DateTime.utc(2026, 12, 24, 13),
          ),
        );
    expect(body['departure'], '2026-12-24T13:00:00.000Z');
    expect(body.containsKey('return'), isFalse);
    expect(body.containsKey('energy_price'), isFalse);
    expect(body['vehicle'], <String, Object?>{
      'energy': 'gasoline',
      'efficiency': 15.6,
      'capacity': 55.0,
    });
  });

  test('maps error answers', () {
    PlannerFailureReason reason(
      int status,
      String body, {
      bool trips = false,
    }) => RoadwayApiPlannerRepository.failureOf(
      status,
      body,
      trips: trips,
    ).reason;

    expect(
      reason(
        422,
        '{"error": "there is no drivable route between these places"}',
      ),
      PlannerFailureReason.noRoute,
    );
    expect(
      reason(422, '{"error": "x", "field": "departure"}'),
      PlannerFailureReason.invalid,
    );
    expect(
      reason(503, '{"error": "x", "code": "trips_disabled"}'),
      PlannerFailureReason.tripsDisabled,
    );
    expect(reason(404, '', trips: true), PlannerFailureReason.tripsDisabled);
    expect(reason(409, '{}'), PlannerFailureReason.limitReached);
    expect(reason(500, 'oops'), PlannerFailureReason.unavailable);
  });

  test('a server that cannot be reached fails instead of hanging', () async {
    final ServerSocket closed = await ServerSocket.bind('127.0.0.1', 0);
    final int port = closed.port;
    await closed.close();
    final RoadwayApiPlannerRepository repository = RoadwayApiPlannerRepository(
      baseUrl: 'http://127.0.0.1:$port',
      token: () async => 'jwt',
    );
    await expectLater(
      repository.search('cali'),
      throwsA(isA<PlannerFailure>()),
    );
    await expectLater(
      RoadwayApiPlannerRepository(baseUrl: '', token: () async => 'jwt').plan(
        TripPlanRequest(
          origin: medellin,
          destination: guatape,
          vehicle: qashqai,
        ),
      ),
      throwsA(
        isA<PlannerFailure>().having(
          (PlannerFailure f) => f.reason,
          'reason',
          PlannerFailureReason.unavailable,
        ),
      ),
    );
  });

  test('posts a trip to save', () async {
    final HttpServer server = await HttpServer.bind('127.0.0.1', 0);
    addTearDown(() => server.close(force: true));
    final List<Object?> bodies = <Object?>[];
    server.listen((HttpRequest request) async {
      bodies.add(jsonDecode(await utf8.decoder.bind(request).join()));
      expect(request.headers.value('authorization'), 'Bearer jwt');
      request.response
        ..statusCode = 201
        ..write('{"data": {"id": "t1"}}');
      await request.response.close();
    });
    final RoadwayApiPlannerRepository repository = RoadwayApiPlannerRepository(
      baseUrl: 'http://127.0.0.1:${server.port}',
      token: () async => 'jwt',
    );

    await repository.save(
      TripDraft(
        origin: medellin,
        destination: guatape,
        kind: TripKind.oneWay,
        departure: DateTime.utc(2026, 12, 24, 13),
        route: 'Autopista',
        distance: const Kilometers(79),
        duration: const Duration(hours: 2),
        cost: Money.units(33900, 'COP', fractionDigits: 0),
      ),
    );

    final Map<String, Object?> body = bodies.single! as Map<String, Object?>;
    expect(body['kind'], 'one_way');
    expect(body['cost'], 33900);
    expect(body['currency'], 'COP');
    expect(body['distance_m'], 79000);
    expect((body['destination']! as Map<String, Object?>)['name'], 'Guatapé');
  });
}
