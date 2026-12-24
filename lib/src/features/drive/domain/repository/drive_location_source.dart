import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';

/// The device's position while driving: every fix, as precise as the device
/// gives them. `LocationRepository.watch` skips the ones closer than 10 m.
abstract interface class DriveLocationSource {
  /// Fixes for as long as it is listened to. Needs the location permission.
  Stream<GeoFix> follow();
}
