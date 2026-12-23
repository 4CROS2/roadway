import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// A road's centre line and what decides where a car sits on it.
final class StreetRoad extends Equatable {
  const StreetRoad({
    required this.points,
    required this.roadClass,
    this.type,
    this.oneway = false,
    this.lanes,
    this.name,
    this.leftHandTraffic = false,
  });

  /// The centre line, in the order it was drawn. On a one-way road traffic
  /// flows in this order.
  final List<GeoPoint> points;

  /// Mapbox Streets class: `primary`, `street`, `service`...
  final String roadClass;

  /// Finer type, such as `parking_aisle` or `driveway`.
  final String? type;
  final bool oneway;

  /// Lanes in total, when the map knows.
  final int? lanes;
  final String? name;

  /// Traffic keeps left in this country (United Kingdom, Japan...).
  final bool leftHandTraffic;

  bool get isParkingAisle => type == 'parking_aisle';

  /// Width of a lane in metres, by class.
  double get laneWidth => switch (roadClass) {
    'motorway' || 'trunk' || 'primary' => 3.5,
    'secondary' || 'tertiary' => 3.2,
    'track' => 2.8,
    _ => 3.0,
  };

  /// Lanes in total: the map's count, else a usual figure for the class.
  int get laneCount {
    final int? lanes = this.lanes;
    if (lanes != null && lanes > 0) return lanes;
    final bool major = switch (roadClass) {
      'motorway' || 'trunk' || 'primary' || 'secondary' => true,
      _ => false,
    };
    if (oneway) return major ? 2 : 1;
    if (roadClass == 'motorway' || roadClass == 'trunk') return 4;
    if (roadClass == 'service' || roadClass == 'track') return 1;
    return 2;
  }

  /// Width of the carriageway in metres.
  double get width {
    final double base = laneCount * laneWidth;
    // A single-lane two-way service road still fits two cars passing slowly.
    return !oneway && laneCount == 1 ? base + 1.5 : base;
  }

  @override
  List<Object?> get props => <Object?>[
    points,
    roadClass,
    type,
    oneway,
    lanes,
    name,
    leftHandTraffic,
  ];
}

enum StreetAreaKind { building, parking }

/// A building footprint or a parking lot.
final class StreetArea extends Equatable {
  const StreetArea({required this.kind, required this.rings});

  final StreetAreaKind kind;

  /// The outline first, then any holes.
  final List<List<GeoPoint>> rings;

  @override
  List<Object?> get props => <Object?>[kind, rings];
}

/// The drivable roads, buildings and parking lots around a point.
final class StreetMap extends Equatable {
  const StreetMap({
    this.roads = const <StreetRoad>[],
    this.areas = const <StreetArea>[],
  });

  static const StreetMap empty = StreetMap();

  final List<StreetRoad> roads;
  final List<StreetArea> areas;

  bool get isEmpty => roads.isEmpty && areas.isEmpty;

  StreetMap merge(StreetMap other) => StreetMap(
    roads: <StreetRoad>[...roads, ...other.roads],
    areas: <StreetArea>[...areas, ...other.areas],
  );

  @override
  List<Object?> get props => <Object?>[roads, areas];
}
