part of 'drive_cubit.dart';

enum DriveStatus {
  /// No trip chosen.
  idle,

  /// The route is shown, before leaving.
  ready,
  driving,
  arrived,
}

final class DriveState extends Equatable {
  const DriveState({
    this.status = DriveStatus.idle,
    this.request,
    this.route,
    this.pose,
    this.progress,
    this.reports = const RoadReports(),
    this.cameras = const <SpeedCamera>[],
    this.alert,
    this.toVerify,
    this.rerouting = false,
    this.locationUnavailable,
    this.reportStatus = Status.initial,
    this.message,
    this.mode = DriveCameraMode.horizon,
    this.following = true,
    this.gyroscope = false,
  });

  final DriveStatus status;

  /// What was planned: its destination and vehicle are kept on a reroute.
  final TripPlanRequest? request;

  /// The route being driven, refreshed with live traffic.
  final RouteOption? route;

  /// The vehicle, snapped to the route.
  final DrivePose? pose;
  final DriveProgress? progress;
  final RoadReports reports;
  final List<SpeedCamera> cameras;

  /// The next thing to warn about; null when nothing is close.
  final DriveAlert? alert;

  /// A report to ask this traveller about, right after passing it.
  final RoadReport? toVerify;

  /// Off the route, planning a new one.
  final bool rerouting;
  final LocationUnavailable? locationUnavailable;

  /// Sending a report.
  final Status reportStatus;

  /// Shown once to the traveller, in Spanish.
  final String? message;
  final DriveCameraMode mode;
  final bool following;
  final bool gyroscope;

  DriveState copyWith({
    DriveStatus? status,
    ValueGetter<TripPlanRequest?>? request,
    ValueGetter<RouteOption?>? route,
    ValueGetter<DrivePose?>? pose,
    ValueGetter<DriveProgress?>? progress,
    RoadReports? reports,
    List<SpeedCamera>? cameras,
    ValueGetter<DriveAlert?>? alert,
    ValueGetter<RoadReport?>? toVerify,
    bool? rerouting,
    ValueGetter<LocationUnavailable?>? locationUnavailable,
    Status? reportStatus,
    ValueGetter<String?>? message,
    DriveCameraMode? mode,
    bool? following,
    bool? gyroscope,
  }) => DriveState(
    status: status ?? this.status,
    request: request != null ? request() : this.request,
    route: route != null ? route() : this.route,
    pose: pose != null ? pose() : this.pose,
    progress: progress != null ? progress() : this.progress,
    reports: reports ?? this.reports,
    cameras: cameras ?? this.cameras,
    alert: alert != null ? alert() : this.alert,
    toVerify: toVerify != null ? toVerify() : this.toVerify,
    rerouting: rerouting ?? this.rerouting,
    locationUnavailable: locationUnavailable != null
        ? locationUnavailable()
        : this.locationUnavailable,
    reportStatus: reportStatus ?? this.reportStatus,
    message: message != null ? message() : this.message,
    mode: mode ?? this.mode,
    following: following ?? this.following,
    gyroscope: gyroscope ?? this.gyroscope,
  );

  @override
  List<Object?> get props => <Object?>[
    status,
    request,
    route,
    pose,
    progress,
    reports,
    cameras,
    alert,
    toVerify,
    rerouting,
    locationUnavailable,
    reportStatus,
    message,
    mode,
    following,
    gyroscope,
  ];
}
