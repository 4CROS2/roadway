import 'package:roadway/src/core/geo/geo_polyline.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/street_map.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/location/domain/usecase/vehicle_spot_resolver.dart';

class VehicleLocationUsecase {
  const new({required this._location, required this._features});

  final LocationRepository _location;
  final MapFeaturesRepository _features;

  /// Device moves shorter than this keep the current spot.
  static const double _minimumMove = 12;

  Future<LocationUnavailable?> ensurePermission() =>
      _location.ensurePermission();

  /// The vehicle's spot as the device moves. Map data is fetched only when
  /// the device moved enough to matter; if it cannot be fetched, the
  /// reported position is used.
  Stream<VehicleSpot> watch() async* {
    GeoFix? last;
    await for (final GeoFix fix in _location.watch()) {
      final GeoFix? previous = last;
      if (previous != null &&
          _metres(previous, fix) < _minimumMove &&
          fix.speed < VehicleSpotResolver.movingSpeed) {
        continue;
      }
      last = fix;
      StreetMap around;
      try {
        around = await _features.around(fix.position);
      } on Exception {
        around = StreetMap.empty;
      }
      yield VehicleSpotResolver.resolve(fix, around);
    }
  }

  static double _metres(GeoFix a, GeoFix b) =>
      GeoPolyline(<GeoPoint>[a.position, b.position]).length * 1000;
}
