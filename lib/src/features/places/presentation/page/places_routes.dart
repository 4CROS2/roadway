import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/presentation/page/places_page.dart';

/// Routes of the places screens, under the home branch:
///
/// * `/home/lodging`, `/home/fuel`, `/home/charging`: around the traveller.
/// * Each with `?lat=&lon=&name=`: around a point, such as a destination.
abstract final class PlacesRoutes {
  /// Location to push for [category], around [center] when given.
  static String location(
    PlaceCategory category, {
    GeoPoint? center,
    String? name,
  }) {
    return Uri(
      path: '/home/${category.apiName}',
      queryParameters: center == null
          ? null
          : <String, String>{
              'lat': center.latitude.toStringAsFixed(5),
              'lon': center.longitude.toStringAsFixed(5),
              if (name != null && name.isNotEmpty) 'name': name,
            },
    ).toString();
  }

  /// Sub-routes of `/home`, one per category.
  static List<RouteBase> get routes => <RouteBase>[
    for (final PlaceCategory category in PlaceCategory.values)
      GoRoute(
        path: category.apiName,
        builder: (BuildContext context, GoRouterState state) =>
            _page(category, state),
      ),
  ];

  static Widget _page(PlaceCategory category, GoRouterState state) {
    final Map<String, String> query = state.uri.queryParameters;
    final double? lat = double.tryParse(query['lat'] ?? '');
    final double? lon = double.tryParse(query['lon'] ?? '');
    final bool valid =
        lat != null && lon != null && lat.abs() <= 90 && lon.abs() <= 180;
    return PlacesPage(
      key: ValueKey<String>(state.uri.toString()),
      category: category,
      center: valid ? GeoPoint(lat, lon) : null,
      centerName: valid ? query['name'] : null,
    );
  }
}
