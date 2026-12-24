import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/domain/repository/places_repository.dart';

/// Places from the Roadway API (`GET /api/places`, `POST /api/places/along`),
/// which needs an Appwrite JWT. Every failure becomes [PlacesUnavailable], so
/// the screen never waits forever.
final class RoadwayApiPlacesRepository implements PlacesRepository {
  RoadwayApiPlacesRepository({
    required this.baseUrl,
    required this.token,
    HttpClient? client,
  }) : _client = client ?? HttpClient();

  final String baseUrl;

  /// Returns a fresh Appwrite JWT.
  final Future<String> Function() token;
  final HttpClient _client;

  static const Duration _connectTimeout = Duration(seconds: 10);
  static const Duration _responseTimeout = Duration(seconds: 15);

  @override
  Future<PlaceSearch> nearby({
    required PlaceCategory category,
    required GeoPoint center,
    required int radius,
  }) {
    return _send(
      category,
      (Uri base) => _client.getUrl(
        base.replace(
          path: '/api/places',
          queryParameters: <String, String>{
            'category': category.apiName,
            'lat': center.latitude.toStringAsFixed(5),
            'lon': center.longitude.toStringAsFixed(5),
            'radius': '$radius',
          },
        ),
      ),
    );
  }

  @override
  Future<PlaceSearch> along({
    required PlaceCategory category,
    required String geometry,
    Duration maxDetour = const Duration(minutes: 10),
  }) {
    return _send(
      category,
      (Uri base) => _client.postUrl(base.replace(path: '/api/places/along')),
      body: <String, Object>{
        'category': category.apiName,
        'geometry': geometry,
        'time_deviation_min': maxDetour.inMinutes.clamp(1, 60),
      },
    );
  }

  Future<PlaceSearch> _send(
    PlaceCategory category,
    Future<HttpClientRequest> Function(Uri base) open, {
    Map<String, Object>? body,
  }) async {
    if (baseUrl.isEmpty) {
      throw const PlacesUnavailable('ROADWAY_API_URL is not configured');
    }
    final String text;
    try {
      final HttpClientRequest request = await open(Uri.parse(baseUrl))
          .timeout(_connectTimeout);
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${await token().timeout(_connectTimeout)}',
      );
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final HttpClientResponse response = await request.close().timeout(
        _responseTimeout,
      );
      text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_responseTimeout);
      if (response.statusCode != HttpStatus.ok) {
        throw PlacesUnavailable('${response.statusCode}');
      }
    } on PlacesUnavailable {
      rethrow;
    } on SocketException catch (error) {
      throw PlacesUnavailable(error.message);
    } on TimeoutException {
      throw const PlacesUnavailable('timeout');
    } on Object catch (error) {
      // No session token, TLS or HTTP failures: the places are just
      // unavailable, never a stuck spinner.
      throw PlacesUnavailable('$error');
    }
    try {
      return parse(jsonDecode(text), fallback: category);
    } on Object catch (error) {
      throw PlacesUnavailable('unexpected response: $error');
    }
  }

  /// Reads the `{"data": {category, places, attribution, expires_at}}`
  /// envelope. Places that cannot be read are skipped.
  static PlaceSearch parse(Object? json, {required PlaceCategory fallback}) {
    final Map<String, Object?> data =
        (json! as Map<String, Object?>)['data']! as Map<String, Object?>;
    final PlaceCategory category =
        PlaceCategory.fromApi(data['category'] as String? ?? '') ?? fallback;
    return PlaceSearch(
      category: category,
      attribution: data['attribution'] as String? ?? 'Datos: Mapbox',
      expiresAt: DateTime.tryParse(data['expires_at'] as String? ?? ''),
      places: <Place>[
        for (final Object? item in data['places'] as List<Object?>? ?? const [])
          if (item case final Map<String, Object?> place)
            if (_place(place, category) case final Place parsed) parsed,
      ],
    );
  }

  static Place? _place(Map<String, Object?> json, PlaceCategory category) {
    final String? id = json['id'] as String?;
    final String? name = json['name'] as String?;
    final Map<String, Object?>? point = json['point'] as Map<String, Object?>?;
    final num? lat = point?['lat'] as num?;
    final num? lon = point?['lon'] as num?;
    if (id == null || name == null || lat == null || lon == null) return null;
    String? text(String key) => switch (json[key]) {
      final String value when value.trim().isNotEmpty => value.trim(),
      _ => null,
    };
    return Place(
      id: id,
      name: name,
      category:
          PlaceCategory.fromApi(json['category'] as String? ?? '') ?? category,
      point: GeoPoint(lat.toDouble(), lon.toDouble()),
      address: text('address') ?? '',
      locality: text('place') ?? '',
      distance: (json['distance_m'] as num?)?.toDouble(),
      routeOffset: (json['route_offset_m'] as num?)?.toDouble(),
      phone: text('phone'),
      website: text('website'),
      brand: text('brand'),
      openHours: _openHours(json['open_hours']),
    );
  }

  static OpenHours? _openHours(Object? json) {
    if (json is! Map<String, Object?>) return null;
    return OpenHours(
      alwaysOpen: json['always_open'] as bool? ?? false,
      periods: <OpenPeriod>[
        for (final Object? item
            in json['periods'] as List<Object?>? ?? const [])
          if (item case final Map<String, Object?> period)
            if (period case {'day': final int day, 'open': final String open})
              OpenPeriod(
                day: day,
                open: open,
                close: period['close'] as String?,
              ),
      ],
    );
  }
}
