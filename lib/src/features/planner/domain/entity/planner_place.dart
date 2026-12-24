import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// A place a trip starts or ends at: a town, an address or a point of
/// interest found by search, or the traveller's own position.
final class PlannerPlace extends Equatable {
  const PlannerPlace({
    required this.id,
    required this.name,
    required this.point,
    this.area = '',
  });

  /// The traveller's position, as the trip's starting point.
  const PlannerPlace.current(GeoPoint point)
    : this(id: currentId, name: 'Tu ubicación', point: point);

  static const String currentId = 'current-location';

  final String id;
  final String name;

  /// Municipality and department ("Guatapé, Antioquia"); empty when unknown.
  final String area;
  final GeoPoint point;

  bool get isCurrent => id == currentId;

  @override
  List<Object?> get props => <Object?>[id, name, area, point];
}
