part of 'vehicle_location_cubit.dart';

@immutable
sealed class VehicleLocationState {
  const VehicleLocationState();
}

/// Not asked yet, or waiting for the first fix.
final class VehicleLocationPending extends VehicleLocationState {
  const VehicleLocationPending();
}

final class VehicleLocationUnavailable extends VehicleLocationState {
  const VehicleLocationUnavailable(this.reason);

  final LocationUnavailable reason;
}

final class VehicleLocated extends VehicleLocationState {
  const VehicleLocated(this.spot);

  final VehicleSpot spot;
}
