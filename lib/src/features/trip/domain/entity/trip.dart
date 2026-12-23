import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/photo.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// Why the traveller stops. Refuel and recharge drive the plan; the rest are
/// the traveller's own choices.
enum StopKind {
  refuel,
  recharge,
  lodging,
  meal,
  place,
  destination;

  bool get restoresRange => this == refuel || this == recharge;
}

final class TripStop extends Equatable {
  const TripStop({
    required this.name,
    required this.kind,
    required this.at,
    required this.position,
    this.note,
  });

  final String name;
  final StopKind kind;

  /// Cumulative distance from the trip's origin.
  final Kilometers at;
  final GeoPoint position;
  final String? note;

  @override
  List<Object?> get props => <Object?>[name, kind, at, position, note];
}

final class Trip extends Equatable {
  const Trip({
    required this.id,
    required this.origin,
    required this.destination,
    required this.startsOn,
    required this.endsOn,
    required this.route,
    required this.stops,
    required this.length,
    required this.travelled,
    required this.estimatedCost,
    this.fuelLevel,
    this.cover,
  });

  final String id;
  final String origin;
  final String destination;
  final DateTime startsOn;
  final DateTime endsOn;

  /// Route geometry, origin first.
  final List<GeoPoint> route;
  final List<TripStop> stops;
  final Kilometers length;
  final Kilometers travelled;
  final Money estimatedCost;

  /// 0..1 tank or battery level, known while the trip is active.
  final double? fuelLevel;

  /// A photo of the destination.
  final Photo? cover;

  String get title => '$origin → $destination';
  double get progress => travelled.fractionOf(length);
  bool get isFinished => !(travelled < length);
  Kilometers get remaining => length - travelled;

  /// Stops still ahead, nearest first.
  List<TripStop> get upcomingStops => stops
      .where((TripStop stop) => stop.at > travelled)
      .toList(growable: false);

  int get energyStops =>
      stops.where((TripStop stop) => stop.kind.restoresRange).length;

  @override
  List<Object?> get props => <Object?>[
    id,
    origin,
    destination,
    startsOn,
    endsOn,
    route,
    stops,
    length,
    travelled,
    estimatedCost,
    fuelLevel,
    cover,
  ];
}
