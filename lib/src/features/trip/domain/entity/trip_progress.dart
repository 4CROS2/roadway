import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/geo_polyline.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// What the traveller's vehicle can do about one stop ahead.
final class StopForecast extends Equatable {
  const StopForecast({
    required this.stop,
    required this.withinReach,
    this.rangeOnArrival,
  });

  final TripStop stop;

  /// Whether the current tank or charge gets the vehicle there.
  final bool withinReach;

  /// Range left when arriving, when the stop is within reach.
  final Kilometers? rangeOnArrival;

  @override
  List<Object?> get props => <Object?>[stop, withinReach, rangeOnArrival];
}

/// Where an active trip stands for a given vehicle: the route split at the
/// vehicle's position, how far its tank reaches and what that means for each
/// stop ahead.
final class TripProgress extends Equatable {
  const TripProgress({
    required this.trip,
    required this.travelledRoute,
    required this.routeAhead,
    required this.position,
    required this.upcoming,
    required this.heading,
    this.reach,
  });

  factory TripProgress.of(Trip trip, Vehicle vehicle) {
    final GeoPolyline line = GeoPolyline(trip.route);
    final (List<GeoPoint> travelled, List<GeoPoint> ahead) = line.splitAt(
      trip.progress,
    );
    final double? level = trip.fuelLevel;
    final Kilometers? reach = level == null
        ? null
        : trip.travelled + Kilometers(vehicle.range.value * level);

    return TripProgress(
      trip: trip,
      travelledRoute: travelled,
      routeAhead: ahead,
      position: line.pointAt(trip.progress),
      heading: GeoPolyline.bearing(
        line.pointAt(trip.progress),
        // Over the next few tens of metres: the direction of the road the car
        // is on, not of the route's next bend.
        line.pointAt(trip.progress + 0.04 / line.length),
      ),
      reach: reach,
      upcoming: <StopForecast>[
        for (final TripStop stop in trip.upcomingStops)
          StopForecast(
            stop: stop,
            withinReach: reach != null && stop.at <= reach,
            rangeOnArrival: reach != null && stop.at <= reach
                ? reach - stop.at
                : null,
          ),
      ],
    );
  }

  final Trip trip;
  final List<GeoPoint> travelledRoute;
  final List<GeoPoint> routeAhead;

  /// The vehicle's position on the route.
  final GeoPoint position;

  /// Compass bearing of the road at [position], in degrees.
  final double heading;

  /// Cumulative km the current tank or charge reaches; null when the fuel
  /// level is unknown.
  final Kilometers? reach;
  final List<StopForecast> upcoming;

  /// The nearest stop ahead, if any.
  StopForecast? get next => upcoming.isEmpty ? null : upcoming.first;

  /// Distance from the vehicle to [stop].
  Kilometers distanceTo(TripStop stop) => stop.at - trip.travelled;

  /// Where the reach ends along the trip (0..1), if known.
  double? get reachFraction => reach?.fractionOf(trip.length);

  @override
  List<Object?> get props => <Object?>[
    trip,
    travelledRoute,
    routeAhead,
    position,
    heading,
    reach,
    upcoming,
  ];
}
