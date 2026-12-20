import 'package:equatable/equatable.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// Places the traveller can look for along a route.
enum PlaceCategory { routes, lodging, fuel, evCharging, places }

/// Everything the home screen shows, loaded at once.
final class HomeSnapshot extends Equatable {
  const HomeSnapshot({
    required this.travellerName,
    required this.vehicle,
    required this.recentTrips,
    this.activeTrip,
    this.categories = PlaceCategory.values,
  });

  final String travellerName;
  final Vehicle vehicle;
  final Trip? activeTrip;
  final List<Trip> recentTrips;
  final List<PlaceCategory> categories;

  @override
  List<Object?> get props => <Object?>[
    travellerName,
    vehicle,
    activeTrip,
    recentTrips,
    categories,
  ];
}
