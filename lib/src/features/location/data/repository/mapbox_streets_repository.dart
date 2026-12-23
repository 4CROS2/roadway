import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/data/source/vector_tile.dart';
import 'package:roadway/src/features/location/domain/entity/street_map.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';

/// Reads roads, buildings and parking lots from the Mapbox Streets v8 vector
/// tiles at zoom 16: full centre lines with their class, one-way flag and lane
/// count, so the car can be lined up with the road and pulled over. Tiles are
/// kept for the session; a point near a tile edge also reads its neighbours.
final class MapboxStreetsRepository implements MapFeaturesRepository {
  MapboxStreetsRepository({required this.accessToken, HttpClient? client})
    : _client = client ?? HttpClient();

  final String accessToken;
  final HttpClient _client;

  static const int zoom = 16;

  /// Tiles kept in memory: a 3 × 3 block around the traveller.
  static const int _cacheSize = 9;
  final LinkedHashMap<(int, int), StreetMap> _cache =
      LinkedHashMap<(int, int), StreetMap>();

  /// Road classes a car can drive on.
  static const Set<String> drivable = <String>{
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

  /// Countries where traffic keeps left (ISO 3166-1 alpha-2).
  static const Set<String> leftHandCountries = <String>{
    'AG',
    'AI',
    'AU',
    'BB',
    'BD',
    'BM',
    'BN',
    'BS',
    'BT',
    'BW',
    'CY',
    'DM',
    'FJ',
    'FK',
    'GB',
    'GD',
    'GG',
    'GY',
    'HK',
    'ID',
    'IE',
    'IM',
    'IN',
    'JE',
    'JM',
    'JP',
    'KE',
    'KI',
    'KN',
    'KY',
    'LC',
    'LK',
    'LS',
    'MO',
    'MS',
    'MT',
    'MU',
    'MV',
    'MW',
    'MY',
    'MZ',
    'NA',
    'NP',
    'NR',
    'NZ',
    'PG',
    'PK',
    'PN',
    'SB',
    'SC',
    'SG',
    'SH',
    'SR',
    'SZ',
    'TC',
    'TH',
    'TL',
    'TO',
    'TT',
    'TV',
    'TZ',
    'UG',
    'VC',
    'VG',
    'VI',
    'WS',
    'ZA',
    'ZM',
    'ZW',
  };

  @override
  Future<StreetMap> around(GeoPoint point, {double radius = 120}) async {
    final double n = math.pow(2, zoom).toDouble();
    final double tx = (point.longitude + 180) / 360 * n;
    final double lat = point.latitude * math.pi / 180;
    final double ty =
        (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n;
    // Tile size in metres at this latitude, to know how close an edge is.
    final double tileMetres = 40075016.686 * math.cos(lat) / n;
    final double reach = radius / tileMetres;
    final int x = tx.floor(), y = ty.floor();
    final Set<(int, int)> tiles = <(int, int)>{
      for (final int dx in <int>[-1, 0, 1])
        for (final int dy in <int>[-1, 0, 1])
          if ((dx == 0 || (dx < 0 ? tx - x < reach : x + 1 - tx < reach)) &&
              (dy == 0 || (dy < 0 ? ty - y < reach : y + 1 - ty < reach)))
            (x + dx, y + dy),
    };
    final List<StreetMap> maps = await Future.wait(<Future<StreetMap>>[
      for (final (int, int) tile in tiles) _tile(tile),
    ]);
    return maps.fold<StreetMap>(
      StreetMap.empty,
      (StreetMap all, StreetMap one) => all.merge(one),
    );
  }

  Future<StreetMap> _tile((int, int) tile) async {
    final StreetMap? cached = _cache.remove(tile);
    if (cached != null) return _cache[tile] = cached;
    final Uri uri = Uri.https(
      'api.mapbox.com',
      '/v4/mapbox.mapbox-streets-v8/$zoom/${tile.$1}/${tile.$2}.vector.pbf',
      <String, String>{'access_token': accessToken},
    );
    final HttpClientRequest request = await _client
        .getUrl(uri)
        .timeout(const Duration(seconds: 8));
    final HttpClientResponse response = await request.close().timeout(
      const Duration(seconds: 10),
    );
    if (response.statusCode == HttpStatus.notFound) {
      // Open sea or nothing mapped: an empty tile.
      await response.drain<void>();
      return _remember(tile, StreetMap.empty);
    }
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw HttpException('Streets tile ${response.statusCode}', uri: uri);
    }
    final BytesBuilder bytes = BytesBuilder(copy: false);
    await response.forEach(bytes.add);
    return _remember(
      tile,
      parse(VectorTile.decode(bytes.takeBytes()), tile: tile),
    );
  }

  StreetMap _remember((int, int) tile, StreetMap map) {
    _cache[tile] = map;
    while (_cache.length > _cacheSize) {
      _cache.remove(_cache.keys.first);
    }
    return map;
  }

  /// The roads, buildings and parking lots of a decoded tile.
  static StreetMap parse(VectorTile data, {required (int, int) tile}) {
    final List<StreetRoad> roads = <StreetRoad>[];
    final List<StreetArea> areas = <StreetArea>[];
    final TileLayer? road = data.layer('road');
    if (road != null) {
      for (final TileFeature f in road.features) {
        final Map<String, Object?> p = f.properties;
        final String? cls = p['class'] as String?;
        if (f.type != TileGeometry.line ||
            !drivable.contains(cls) ||
            p['structure'] == 'tunnel') {
          continue;
        }
        final Object? lanes = p['lane_count'] ?? p['lanes'];
        for (final List<(int, int)> line in f.geometry) {
          roads.add(
            StreetRoad(
              points: _points(line, tile, road.extent),
              roadClass: cls!,
              type: p['type'] as String?,
              oneway: p['oneway'] == 'true' || p['oneway'] == true,
              lanes: lanes is num ? lanes.round() : int.tryParse('$lanes'),
              name: p['name'] as String?,
              leftHandTraffic: leftHandCountries.contains(p['iso_3166_1']),
            ),
          );
        }
      }
    }
    final TileLayer? building = data.layer('building');
    if (building != null) {
      for (final TileFeature f in building.features) {
        if (f.type != TileGeometry.polygon) continue;
        areas.add(
          StreetArea(
            kind: StreetAreaKind.building,
            rings: <List<GeoPoint>>[
              for (final List<(int, int)> ring in f.geometry)
                _points(ring, tile, building.extent),
            ],
          ),
        );
      }
    }
    final TileLayer? landuse = data.layer('landuse');
    if (landuse != null) {
      for (final TileFeature f in landuse.features) {
        if (f.type != TileGeometry.polygon ||
            f.properties['class'] != 'parking') {
          continue;
        }
        areas.add(
          StreetArea(
            kind: StreetAreaKind.parking,
            rings: <List<GeoPoint>>[
              for (final List<(int, int)> ring in f.geometry)
                _points(ring, tile, landuse.extent),
            ],
          ),
        );
      }
    }
    return StreetMap(roads: roads, areas: areas);
  }

  static List<GeoPoint> _points(
    List<(int, int)> coordinates,
    (int, int) tile,
    int extent,
  ) {
    final double n = math.pow(2, zoom).toDouble();
    return <GeoPoint>[
      for (final (int px, int py) in coordinates)
        _toGeo((tile.$1 + px / extent) / n, (tile.$2 + py / extent) / n),
    ];
  }

  /// Web Mercator unit square (0..1, y down) to latitude and longitude.
  static GeoPoint _toGeo(double u, double v) {
    final double longitude = u * 360 - 180;
    final double latitude =
        math.atan(_sinh(math.pi * (1 - 2 * v))) * 180 / math.pi;
    return GeoPoint(latitude, longitude);
  }

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;
}
