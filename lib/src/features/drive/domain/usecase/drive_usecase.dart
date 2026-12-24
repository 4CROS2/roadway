import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_location_source.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_repository.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';

/// What a drive needs from outside: the device's position, other travellers'
/// reports, cameras and new routes.
class DriveUsecase {
  const DriveUsecase({
    required this._repository,
    required this._location,
    required this._source,
    required this._planner,
  });

  final DriveRepository _repository;
  final LocationRepository _location;
  final DriveLocationSource _source;
  final PlannerRepository _planner;

  Future<LocationUnavailable?> ensurePermission() =>
      _location.ensurePermission();

  Stream<GeoFix> follow() => _source.follow();

  /// Reports along [area]. Whatever the server sends, one that nobody
  /// confirmed is visible only to the traveller who made it.
  Future<RoadReports> reports({
    required List<GeoPoint> area,
    required GeoPoint position,
  }) async {
    final RoadReports reports = await _repository.reports(
      area: area,
      position: position,
    );
    return RoadReports(
      visible: <RoadReport>[
        for (final RoadReport report in reports.visible)
          if (report.confirmed || report.mine) report,
      ],
      toVerify: <RoadReport>[
        for (final RoadReport report in reports.toVerify)
          if (!report.mine) report,
      ],
    );
  }

  Future<List<SpeedCamera>> cameras(List<GeoPoint> route) =>
      _repository.camerasAlong(route);

  Future<RoadReport> report(
    RoadSignKind kind,
    GeoPoint point, {
    double? heading,
  }) => _repository.report(kind, point, heading: heading);

  /// The report after the vote; null when it no longer exists.
  Future<RoadReport?> vote(
    String id, {
    required bool present,
    required GeoPoint position,
  }) => _repository.vote(id, present: present, position: position);

  /// Routes from [position] to the destination of [request], leaving now.
  /// Never empty: without a usable one it throws a [PlannerFailure].
  Future<List<RouteOption>> routesFrom(
    GeoPoint position,
    TripPlanRequest request,
  ) async {
    final TripPlan plan = await _planner.plan(
      TripPlanRequest(
        origin: PlannerPlace.current(position),
        destination: request.destination,
        vehicle: request.vehicle,
      ),
    );
    final List<RouteOption> routes = <RouteOption>[
      for (final RouteOption option in plan.outbound.options)
        if (option.path.length > 1) option,
    ];
    if (routes.isEmpty) {
      throw const PlannerFailure(PlannerFailureReason.noRoute);
    }
    return routes;
  }

  /// The route to take for a driver who left theirs. [routes] is not empty.
  static RouteOption quickest(List<RouteOption> routes) => routes.reduce(
    (RouteOption a, RouteOption b) => b.duration < a.duration ? b : a,
  );
}
