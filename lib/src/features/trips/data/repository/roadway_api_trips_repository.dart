import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/trips/domain/entity/saved_trip.dart';
import 'package:roadway/src/features/trips/domain/repository/trips_repository.dart';

/// Saved trips from the Roadway API (`/api/trips`), which needs an Appwrite
/// JWT and scopes every request to the signed-in traveller.
final class RoadwayApiTripsRepository implements TripsRepository {
  RoadwayApiTripsRepository({
    required this.baseUrl,
    required this.token,
    HttpClient? client,
  }) : _client = client ?? HttpClient();

  final String baseUrl;

  /// Returns a fresh Appwrite JWT.
  final Future<String> Function() token;
  final HttpClient _client;

  @override
  Future<List<SavedTrip>> list() async {
    final Object? data = await _send('GET', '/api/trips');
    try {
      return <SavedTrip>[
        for (final Object? item in data as List<Object?>? ?? const [])
          parse(item! as Map<String, Object?>),
      ]..sort((SavedTrip a, SavedTrip b) => b.departure.compareTo(a.departure));
    } on Object catch (error) {
      throw TripsFailure(TripsFailureReason.unavailable, '$error');
    }
  }

  @override
  Future<void> delete(String id) async {
    await _send('DELETE', '/api/trips/${Uri.encodeComponent(id)}');
  }

  /// One trip of `GET /api/trips`.
  static SavedTrip parse(Map<String, Object?> json) {
    PlannerPlace stop(Object? raw, String id) {
      final Map<String, Object?> map = raw! as Map<String, Object?>;
      final Map<String, Object?> point = map['point']! as Map<String, Object?>;
      return PlannerPlace(
        id: id,
        name: map['name'] as String? ?? '',
        point: GeoPoint(
          (point['lat']! as num).toDouble(),
          (point['lon']! as num).toDouble(),
        ),
      );
    }

    final String id = json['id']! as String;
    final String? back = json['return'] as String?;
    return SavedTrip(
      id: id,
      origin: stop(json['origin'], '$id-origin'),
      destination: stop(json['destination'], '$id-destination'),
      kind: json['kind'] == 'round_trip' ? TripKind.roundTrip : TripKind.oneWay,
      departure: DateTime.parse(json['departure']! as String),
      returnAt: back == null ? null : DateTime.parse(back),
      route: json['route'] as String? ?? '',
      distance: Kilometers(((json['distance_m'] as num?) ?? 0) / 1000),
      duration: Duration(seconds: ((json['duration_s'] as num?) ?? 0).round()),
      cost: Money(
        (json['cost'] as num? ?? 0).round(),
        json['currency'] as String? ?? 'COP',
        fractionDigits: 0,
      ),
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Future<Object?> _send(String method, String path) async {
    if (baseUrl.isEmpty) {
      throw const TripsFailure(
        TripsFailureReason.unavailable,
        'ROADWAY_API_URL is not configured',
      );
    }
    final Uri uri = Uri.parse(baseUrl).replace(path: path);
    try {
      final HttpClientRequest request = await _client
          .openUrl(method, uri)
          .timeout(const Duration(seconds: 10));
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${await token().timeout(const Duration(seconds: 10))}',
      );
      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final String body = await response.transform(utf8.decoder).join();
      switch (response.statusCode) {
        case HttpStatus.ok:
          return (jsonDecode(body) as Map<String, Object?>)['data'];
        case HttpStatus.noContent:
          return null;
        case HttpStatus.notFound:
          throw const TripsFailure(TripsFailureReason.notFound);
        case HttpStatus.serviceUnavailable when body.contains('trips_disabled'):
          throw const TripsFailure(TripsFailureReason.disabled);
        default:
          throw TripsFailure(
            TripsFailureReason.unavailable,
            '${response.statusCode}',
          );
      }
    } on TripsFailure {
      rethrow;
    } on SocketException catch (error) {
      throw TripsFailure(TripsFailureReason.offline, error.message);
    } on TimeoutException {
      throw const TripsFailure(TripsFailureReason.offline, 'timeout');
    } on Exception catch (error) {
      // No session token, TLS or malformed answers: unavailable, never a
      // stuck spinner.
      throw TripsFailure(TripsFailureReason.unavailable, '$error');
    }
  }
}
