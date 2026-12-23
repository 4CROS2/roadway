import 'dart:convert';
import 'dart:io';

import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';

/// Reads roads, buildings and parking lots around a point from the Mapbox
/// Streets vector tiles, through the Tilequery API: one request returns the
/// closest point of each nearby feature and its distance.
final class MapboxFeaturesRepository implements MapFeaturesRepository {
  MapboxFeaturesRepository({required this.accessToken, HttpClient? client})
    : _client = client ?? HttpClient();

  final String accessToken;
  final HttpClient _client;

  /// Road classes a car can drive on (Mapbox Streets v8).
  static const Set<String> _drivable = <String>{
    'motorway',
    'motorway_link',
    'trunk',
    'trunk_link',
    'primary',
    'primary_link',
    'secondary',
    'secondary_link',
    'tertiary',
    'tertiary_link',
    'street',
    'street_limited',
    'service',
    'track',
  };

  @override
  Future<List<NearbyFeature>> around(
    GeoPoint point, {
    double radius = 150,
  }) async {
    final Uri uri = Uri.https(
      'api.mapbox.com',
      '/v4/mapbox.mapbox-streets-v8/tilequery/'
          '${point.longitude},${point.latitude}.json',
      <String, String>{
        'radius': '${radius.round()}',
        'limit': '50',
        'layers': 'road,building,landuse',
        'dedupe': 'true',
        'access_token': accessToken,
      },
    );
    final HttpClientRequest request = await _client.getUrl(uri);
    final HttpClientResponse response = await request.close().timeout(
      const Duration(seconds: 8),
    );
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw HttpException('Tilequery ${response.statusCode}', uri: uri);
    }
    final Map<String, Object?> body = jsonDecode(
      await response.transform(utf8.decoder).join(),
    ) as Map<String, Object?>;
    return <NearbyFeature>[
      for (final Object? f in body['features']! as List<Object?>)
        ?_feature(f! as Map<String, Object?>),
    ];
  }

  static NearbyFeature? _feature(Map<String, Object?> feature) {
    final Map<String, Object?> properties =
        feature['properties']! as Map<String, Object?>;
    final Map<String, Object?> geometry =
        feature['geometry']! as Map<String, Object?>;
    final List<Object?> coordinates = geometry['coordinates']! as List<Object?>;
    final Map<String, Object?> query =
        properties['tilequery']! as Map<String, Object?>;
    final String? layer = query['layer'] as String?;
    final String? cls = properties['class'] as String?;
    final NearbyKind kind = switch (layer) {
      'road' when _drivable.contains(cls) => NearbyKind.road,
      'road' => NearbyKind.footway,
      'building' => NearbyKind.building,
      'landuse' when cls == 'parking' => NearbyKind.parking,
      _ => NearbyKind.other,
    };
    return NearbyFeature(
      kind: kind,
      closest: GeoPoint(
        (coordinates[1]! as num).toDouble(),
        (coordinates[0]! as num).toDouble(),
      ),
      distance: (query['distance'] as num? ?? 0).toDouble(),
      type: properties['type'] as String?,
      name: properties['name'] as String?,
    );
  }
}
