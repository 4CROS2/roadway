import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';

/// Road reports and speed cameras. Every failure is thrown as a
/// [DriveFailure].
abstract interface class DriveRepository {
  /// Reports inside the box of [area], and those to verify near [position].
  Future<RoadReports> reports({
    required List<GeoPoint> area,
    required GeoPoint position,
  });

  Future<RoadReport> report(
    RoadSignKind kind,
    GeoPoint point, {
    double? heading,
  });

  /// Says whether [id] is still there, seen from [position]. Returns the
  /// report after the vote, already expired if the vote took it down, or null
  /// when it no longer exists.
  Future<RoadReport?> vote(
    String id, {
    required bool present,
    required GeoPoint position,
  });

  Future<List<SpeedCamera>> camerasAlong(List<GeoPoint> route);
}

enum DriveFailureReason {
  offline,
  unavailable,

  /// This server does not keep reports.
  disabled,

  /// Too many reports in a short time.
  limitReached,

  /// Too far from the report to say.
  tooFar,
}

final class DriveFailure implements Exception {
  const DriveFailure(this.reason, [this.detail = '']);

  final DriveFailureReason reason;
  final String detail;

  @override
  String toString() => 'DriveFailure(${reason.name}): $detail';
}
