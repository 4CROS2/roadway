import 'package:roadway/src/core/geo/map_viewport.dart';

/// Mapbox styles the app renders static maps with.
enum MapboxStyle {
  outdoors('mapbox/outdoors-v12'),
  satellite('mapbox/satellite-streets-v12'),
  light('mapbox/light-v11'),
  dark('mapbox/dark-v11');

  const MapboxStyle(this.path);

  /// `<username>/<style id>`; a custom Mapbox Studio style fits here too.
  final String path;
}

/// Builds Mapbox Static Images API requests for a [MapViewport], so the image
/// and anything the app draws over it share one projection.
final class MapboxStaticMap {
  const MapboxStaticMap({required this.accessToken});

  /// The API serves at most 1280 px per side.
  static const double maxSide = 1280;

  final String accessToken;

  bool get isConfigured => accessToken.isNotEmpty;

  /// The logo and attribution are drawn by the app next to the map, because
  /// the bottom of the image fades into the page.
  Uri imageUri(
    MapViewport viewport, {
    MapboxStyle style = MapboxStyle.outdoors,
    bool retina = true,
  }) {
    final int width = viewport.size.width.clamp(1, maxSide).round();
    final int height = viewport.size.height.clamp(1, maxSide).round();
    final String camera = <String>[
      viewport.center.longitude.toStringAsFixed(5),
      viewport.center.latitude.toStringAsFixed(5),
      viewport.zoom.toStringAsFixed(3),
      '0',
    ].join(',');
    return Uri.https(
      'api.mapbox.com',
      '/styles/v1/${style.path}/static/$camera/'
          '${width}x$height${retina ? '@2x' : ''}',
      <String, String>{
        'access_token': accessToken,
        'attribution': 'false',
        'logo': 'false',
      },
    );
  }
}
