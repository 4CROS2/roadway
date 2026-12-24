import 'dart:async';

import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_location_source.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_repository.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';

import '../planner/planner_fakes.dart';

/// Metres in a degree of latitude, and of longitude on the equator, where
/// these tests drive.
const double metresPerDegree = 111194.92664;

final DateTime start = DateTime.utc(2026, 12, 24, 13);

/// A point [east] and [north] metres from (0, 0).
GeoPoint at(double east, [double north = 0]) =>
    GeoPoint(north / metresPerDegree, east / metresPerDegree);

/// A straight road east, with a vertex every [step] metres.
List<GeoPoint> straight(double length, {double step = 100}) => <GeoPoint>[
  for (double x = 0; x <= length; x += step) at(x),
];

RouteOption route(
  List<GeoPoint> path, {
  Duration duration = const Duration(minutes: 10),
  List<RouteJam> jams = const <RouteJam>[],
  List<TollCharge> tolls = const <TollCharge>[],
}) => RouteOption(
  summary: 'Vía',
  path: path,
  distance: const Kilometers(10),
  duration: duration,
  delay: Duration.zero,
  traffic: TrafficLevel.light,
  arrival: start.add(duration),
  energy: EnergyUse(
    amount: 1,
    unit: 'L',
    cost: Money.units(0, 'COP', fractionDigits: 0),
    stops: 0,
  ),
  tolls: tolls,
  tollsTotal: Money.units(0, 'COP', fractionDigits: 0),
  tollsUnpriced: 0,
  cost: Money.units(0, 'COP', fractionDigits: 0),
  jams: jams,
);

TripPlan planOf(List<RouteOption> options) => TripPlan(
  outbound: LegPlan(
    origin: at(0),
    destination: at(10000),
    departure: start,
    options: options,
  ),
  currency: 'COP',
);

const TripPlanRequest request = TripPlanRequest(
  origin: medellin,
  destination: guatape,
  vehicle: qashqai,
);

GeoFix fix(
  double east, {
  double north = 0,
  double? heading = 90,
  double speed = 15,
  double accuracy = 5,
}) => GeoFix(
  position: at(east, north),
  heading: heading,
  speed: speed,
  accuracy: accuracy,
);

RoadReport roadReport(
  String id,
  GeoPoint point, {
  bool confirmed = false,
  bool mine = false,
  RoadSignKind kind = RoadSignKind.pothole,
  DateTime? expiresAt,
}) => RoadReport(
  id: id,
  kind: kind,
  point: point,
  createdAt: start,
  confirmed: confirmed,
  mine: mine,
  expiresAt: expiresAt,
);

final class FakeDriveRepository implements DriveRepository {
  RoadReports answer = const RoadReports();
  List<SpeedCamera> cameras = const <SpeedCamera>[];
  DriveFailure? reportsFailure;
  DriveFailure? camerasFailure;
  DriveFailure? reportFailure;
  DriveFailure? voteFailure;

  /// What a vote leaves; null when the report no longer exists.
  RoadReport? voted;

  /// When set, camerasAlong() waits for it.
  Completer<void>? camerasGate;

  int reportsAsked = 0;
  int camerasAsked = 0;
  final List<(RoadSignKind, GeoPoint)> sent = <(RoadSignKind, GeoPoint)>[];
  final List<(String, bool)> votes = <(String, bool)>[];

  @override
  Future<RoadReports> reports({
    required List<GeoPoint> area,
    required GeoPoint position,
  }) async {
    reportsAsked++;
    if (reportsFailure case final DriveFailure failure) throw failure;
    return answer;
  }

  @override
  Future<RoadReport> report(
    RoadSignKind kind,
    GeoPoint point, {
    double? heading,
  }) async {
    if (reportFailure case final DriveFailure failure) throw failure;
    sent.add((kind, point));
    final RoadReport report = roadReport('own', point, mine: true, kind: kind);
    answer = RoadReports(visible: <RoadReport>[...answer.visible, report]);
    return report;
  }

  @override
  Future<RoadReport?> vote(
    String id, {
    required bool present,
    required GeoPoint position,
  }) async {
    votes.add((id, present));
    if (voteFailure case final DriveFailure failure) throw failure;
    return voted;
  }

  @override
  Future<List<SpeedCamera>> camerasAlong(List<GeoPoint> route) async {
    camerasAsked++;
    await camerasGate?.future;
    if (camerasFailure case final DriveFailure failure) throw failure;
    return cameras;
  }
}

/// The device: its permission and the fixes a test sends.
final class FakeDevice implements LocationRepository, DriveLocationSource {
  LocationUnavailable? unavailable;
  Completer<void>? permissionGate;
  final StreamController<GeoFix> fixes = StreamController<GeoFix>.broadcast(
    sync: true,
  );

  bool get followed => fixes.hasListener;

  @override
  Future<LocationUnavailable?> ensurePermission() async {
    await permissionGate?.future;
    return unavailable;
  }

  @override
  Stream<GeoFix> follow() => fixes.stream;

  @override
  Stream<GeoFix> watch() => throw UnimplementedError();
}
