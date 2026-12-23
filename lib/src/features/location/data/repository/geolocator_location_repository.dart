import 'package:geolocator/geolocator.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';

final class GeolocatorLocationRepository implements LocationRepository {
  const GeolocatorLocationRepository();

  @override
  Future<LocationUnavailable?> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return .serviceOff;
    }
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == .denied) {
      permission = await Geolocator.requestPermission();
    }
    return switch (permission) {
      .denied => .denied,
      .deniedForever => .deniedForever,
      _ => null,
    };
  }

  @override
  Stream<GeoFix> watch() =>
      Geolocator.getPositionStream(
        locationSettings: const LocationSettings(distanceFilter: 10),
      ).map(
        (Position p) => GeoFix(
          position: GeoPoint(p.latitude, p.longitude),
          heading: p.heading >= 0 ? p.heading : null,
          speed: p.speed < 0 ? 0 : p.speed,
          accuracy: p.accuracy,
        ),
      );
}
