import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/places/data/repository/roadway_api_places_repository.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/domain/repository/places_repository.dart';

/// The shape `/api/places` answers with.
const String _answer = '''
{"data": {
  "category": "fuel",
  "attribution": "Datos: Mapbox",
  "expires_at": "2026-12-23T17:10:00Z",
  "places": [
    {"id": "dXJu1", "name": "Primax - Avenida Oriental", "category": "fuel",
     "address": "Avenida Oriental", "place": "Medellín, 050012, Colombia",
     "point": {"lat": 6.24104, "lon": -75.5699}, "distance_m": 859,
     "phone": "+5718000913776", "website": "http://www.primax.com.co/",
     "brand": "Esso",
     "open_hours": {"always_open": true, "periods": [{"day": 0, "open": "00:00"}]}},
    {"id": "dXJu2", "name": "Gasolina", "category": "fuel", "address": "",
     "place": "Medellín, 050012, Colombia",
     "point": {"lat": 6.24128, "lon": -75.57107}, "distance_m": 913},
    {"id": "broken", "name": "Sin punto"}
  ]
}}
''';

void main() {
  test('parse reads places and skips unreadable ones', () {
    final PlaceSearch search = RoadwayApiPlacesRepository.parse(
      jsonDecode(_answer),
      fallback: PlaceCategory.lodging,
    );
    expect(search.category, PlaceCategory.fuel);
    expect(search.attribution, 'Datos: Mapbox');
    expect(search.expiresAt, DateTime.utc(2026, 12, 23, 17, 10));
    expect(search.places, hasLength(2));

    final Place first = search.places.first;
    expect(first.name, 'Primax - Avenida Oriental');
    expect(first.point, const GeoPoint(6.24104, -75.5699));
    expect(first.distance, 859);
    expect(first.phone, '+5718000913776');
    expect(first.brand, 'Esso');
    expect(first.openHours?.alwaysOpen, isTrue);
    expect(first.where, 'Avenida Oriental · Medellín');

    final Place second = search.places.last;
    expect(second.phone, isNull);
    expect(second.openHours, isNull);
    expect(second.where, 'Medellín, 050012, Colombia');
  });

  group('over HTTP', () {
    late HttpServer server;
    late List<HttpRequest> requests;
    late List<String> bodies;
    int status = 200;

    setUp(() async {
      requests = <HttpRequest>[];
      bodies = <String>[];
      status = 200;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((HttpRequest request) async {
        requests.add(request);
        bodies.add(await utf8.decoder.bind(request).join());
        request.response.statusCode = status;
        request.response.headers.contentType = ContentType.json;
        request.response.write(status == 200 ? _answer : '{"error": "x"}');
        await request.response.close();
      });
    });

    tearDown(() => server.close(force: true));

    RoadwayApiPlacesRepository repository({Future<String> Function()? token}) =>
        RoadwayApiPlacesRepository(
          baseUrl: 'http://${server.address.host}:${server.port}',
          token: token ?? () async => 'jwt',
        );

    test('nearby sends the category, point, radius and token', () async {
      final PlaceSearch search = await repository().nearby(
        category: PlaceCategory.fuel,
        center: const GeoPoint(6.2476, -75.5658),
        radius: 5000,
      );
      expect(search.places, hasLength(2));
      final HttpRequest request = requests.single;
      expect(request.method, 'GET');
      expect(request.uri.path, '/api/places');
      expect(request.uri.queryParameters, <String, String>{
        'category': 'fuel',
        'lat': '6.24760',
        'lon': '-75.56580',
        'radius': '5000',
      });
      expect(request.headers.value('authorization'), 'Bearer jwt');
    });

    test('along posts the route and the detour', () async {
      await repository().along(
        category: PlaceCategory.charging,
        geometry: 'abc',
        maxDetour: const Duration(minutes: 7),
      );
      expect(requests.single.method, 'POST');
      expect(requests.single.uri.path, '/api/places/along');
      expect(jsonDecode(bodies.single), <String, Object>{
        'category': 'charging',
        'geometry': 'abc',
        'time_deviation_min': 7,
      });
    });

    test('an error status is PlacesUnavailable', () async {
      status = 503;
      await expectLater(
        repository().nearby(
          category: PlaceCategory.lodging,
          center: const GeoPoint(6, -75),
          radius: 5000,
        ),
        throwsA(isA<PlacesUnavailable>()),
      );
    });

    test('a missing session is PlacesUnavailable', () async {
      await expectLater(
        repository(token: () async => throw StateError('no session')).nearby(
          category: PlaceCategory.lodging,
          center: const GeoPoint(6, -75),
          radius: 5000,
        ),
        throwsA(isA<PlacesUnavailable>()),
      );
    });
  });

  test('without an API URL it is unavailable', () async {
    await expectLater(
      RoadwayApiPlacesRepository(baseUrl: '', token: () async => 'jwt').nearby(
        category: PlaceCategory.lodging,
        center: const GeoPoint(6, -75),
        radius: 5000,
      ),
      throwsA(isA<PlacesUnavailable>()),
    );
  });
}
