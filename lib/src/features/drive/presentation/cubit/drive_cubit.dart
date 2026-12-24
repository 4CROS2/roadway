import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/state/status.dart';
import 'package:roadway/src/core/state/value_getter.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/features/drive/domain/entity/drive_progress.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_repository.dart';
import 'package:roadway/src/features/drive/domain/usecase/drive_guide.dart';
import 'package:roadway/src/features/drive/domain/usecase/drive_usecase.dart';
import 'package:roadway/src/features/drive/domain/usecase/report_questions.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_line.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';

part 'drive_state.dart';

/// The trip being driven: follows the device along the route, plans again
/// when the driver leaves it or traffic changes, and shares reports with
/// other travellers.
///
/// Every drive has a generation: an answer that arrives after the drive
/// changed or ended is ignored.
class DriveCubit extends Cubit<DriveState> {
  DriveCubit({
    required this._usecase,
    DateTime Function()? clock,
    this._reportsEvery = const Duration(seconds: 30),
    this._trafficEvery = const Duration(minutes: 3),
    this._retryAfter = const Duration(seconds: 5),
  }) : _clock = clock ?? DateTime.now,
       super(const DriveState());

  final DriveUsecase _usecase;
  final DateTime Function() _clock;
  final Duration _reportsEvery;
  final Duration _trafficEvery;

  /// Wait before planning again after a failure, doubled up to four times,
  /// and before looking for the device's position again.
  final Duration _retryAfter;

  /// How far this device's clock may be behind the server's.
  static const Duration _clockSkew = Duration(minutes: 1);

  /// After a new route, metres to move before asking for another one: a
  /// vehicle parked away from any road is always off its route.
  static const double _rerouteDistance = 100;

  /// Metres of uncertainty only a blurred location has.
  static const double _approximateAccuracy = 1000;

  final ReportQuestions _questions = ReportQuestions();
  DriveGuide? _guide;
  StreamSubscription<GeoFix>? _fixes;
  Timer? _reportsTimer;
  Timer? _trafficTimer;
  Timer? _rerouteTimer;
  Timer? _locationTimer;

  int _generation = 0;
  bool _starting = false;
  GeoFix? _lastFix;
  bool _warnedImprecise = false;
  bool _offRoute = false;
  bool _planning = false;
  int _failedReroutes = 0;
  GeoPoint? _reroutedFrom;
  DateTime? _routeSince;

  int _camerasAsked = 0;
  bool _camerasPending = false;
  int _reportsAsked = 0;
  int _reportsShown = 0;
  bool _reportsDisabled = false;

  /// Shows [route] of [request], ready to leave.
  void prepare(TripPlanRequest request, RouteOption route) {
    _reset();
    _guide = DriveGuide(route);
    _routeSince = _clock();
    emit(
      DriveState(
        status: DriveStatus.ready,
        request: request,
        route: route,
        mode: state.mode,
        gyroscope: state.gyroscope,
      ),
    );
    unawaited(_loadCameras());
    unawaited(_loadReports());
  }

  /// Asks for the location and starts driving. After a refusal, asks again.
  Future<void> start() async {
    final bool lost =
        state.status == DriveStatus.driving &&
        state.locationUnavailable != null;
    if (_starting || (state.status != DriveStatus.ready && !lost)) return;
    final int generation = _generation;
    _starting = true;
    final LocationUnavailable? unavailable = await _permission();
    if (_stale(generation)) return;
    _starting = false;
    if (unavailable != null) {
      emit(state.copyWith(locationUnavailable: () => unavailable));
      return;
    }
    emit(
      state.copyWith(
        status: DriveStatus.driving,
        following: true,
        locationUnavailable: () => null,
      ),
    );
    _follow();
    _reportsTimer ??= Timer.periodic(_reportsEvery, (_) {
      unawaited(_loadReports());
      if (_camerasPending) unawaited(_loadCameras());
    });
    _trafficTimer ??= Timer.periodic(_trafficEvery, (_) {
      unawaited(_plan(reroute: false));
    });
  }

  /// Ends the drive.
  void stop() {
    _reset();
    emit(DriveState(mode: state.mode));
  }

  /// Reports [kind] where the vehicle is.
  Future<void> report(RoadSignKind kind) async {
    if (state.status != DriveStatus.driving ||
        state.reportStatus.isLoading ||
        !RoadSignKind.reportable.contains(kind)) {
      return;
    }
    final DrivePose? pose = state.pose;
    if (pose == null) {
      clearMessage();
      emit(
        state.copyWith(
          reportStatus: Status.failure,
          message: () =>
              'Aún no tenemos tu ubicación. Inténtalo en un momento.',
        ),
      );
      return;
    }
    final int generation = _generation;
    emit(state.copyWith(reportStatus: Status.loading, message: () => null));
    try {
      final RoadReport report = await _usecase.report(
        kind,
        pose.position,
        heading: pose.heading,
      );
      if (_stale(generation)) return;
      _questions.settle(report.id);
      _show(
        report,
        message: report.confirmed
            ? 'Gracias. Ya se lo mostramos a otros viajeros.'
            : 'Gracias. Lo mostraremos cuando otros viajeros lo confirmen.',
      );
      unawaited(_loadReports());
    } on DriveFailure catch (failure) {
      if (_stale(generation)) return;
      emit(
        state.copyWith(
          reportStatus: Status.failure,
          message: () => _reportMessage(failure),
        ),
      );
    }
  }

  /// Answers [DriveState.toVerify].
  Future<void> verify({required bool present}) async {
    final RoadReport? question = state.toVerify;
    final DrivePose? pose = state.pose;
    if (question == null || pose == null) return;
    final int generation = _generation;
    _questions.close();
    emit(state.copyWith(toVerify: () => null, message: () => null));
    try {
      final RoadReport? report = await _usecase.vote(
        question.id,
        present: present,
        position: pose.position,
      );
      if (_stale(generation)) return;
      final bool gone =
          report == null || report.isExpired(_clock().add(_clockSkew));
      if (gone) _drop(question.id);
      if (report == null) return;
      emit(
        state.copyWith(
          message: () => present
              ? 'Gracias por confirmarlo.'
              : gone
              ? 'Gracias. Ya no lo mostraremos.'
              : 'Gracias. Dejaremos de mostrarlo si otros viajeros tampoco lo '
                    'ven.',
        ),
      );
      unawaited(_loadReports());
    } on DriveFailure catch (failure) {
      if (_stale(generation)) return;
      emit(state.copyWith(message: () => _voteMessage(failure)));
    }
  }

  /// The message was shown.
  void clearMessage() => emit(state.copyWith(message: () => null));

  void toggleMode() => emit(
    state.copyWith(
      mode: state.mode == DriveCameraMode.horizon
          ? DriveCameraMode.overhead
          : DriveCameraMode.horizon,
    ),
  );

  void toggleGyroscope() => emit(state.copyWith(gyroscope: !state.gyroscope));

  /// The traveller dragged the map away from the vehicle.
  void panned() => emit(state.copyWith(following: false));

  /// Back to following the vehicle.
  void recenter() => emit(state.copyWith(following: true));

  bool _stale(int generation) => isClosed || generation != _generation;

  /// Leaves the current drive: nothing of it changes the state from now on.
  void _reset() {
    _generation++;
    _halt();
    _guide = null;
    _questions.close();
    _starting = false;
    _lastFix = null;
    _warnedImprecise = false;
    _planning = false;
    _reroutedFrom = null;
    _routeSince = null;
    _camerasPending = false;
    _reportsDisabled = false;
  }

  /// Stops following the device and polling.
  void _halt() {
    unawaited(_fixes?.cancel());
    _fixes = null;
    _reportsTimer?.cancel();
    _reportsTimer = null;
    _trafficTimer?.cancel();
    _trafficTimer = null;
    _locationTimer?.cancel();
    _locationTimer = null;
    _backOnRoute();
  }

  void _backOnRoute() {
    _offRoute = false;
    _failedReroutes = 0;
    _rerouteTimer?.cancel();
    _rerouteTimer = null;
  }

  Future<LocationUnavailable?> _permission() async {
    try {
      return await _usecase.ensurePermission();
    } on Object {
      // Another request is on screen, or the platform failed: can be retried.
      return LocationUnavailable.denied;
    }
  }

  void _follow() {
    _locationTimer?.cancel();
    _locationTimer = null;
    unawaited(_fixes?.cancel());
    _fixes = _usecase.follow().listen(
      _onFix,
      onError: (Object _) => _lostLocation(),
      onDone: _lostLocation,
    );
  }

  /// The device stopped giving its position: looks for it again in a while.
  void _lostLocation() {
    _locationTimer ??= Timer(_retryAfter, () async {
      final int generation = _generation;
      final LocationUnavailable? unavailable = await _permission();
      if (_stale(generation) || state.status != DriveStatus.driving) return;
      _locationTimer = null;
      if (unavailable == null) return _follow();
      emit(state.copyWith(locationUnavailable: () => unavailable));
      // Asking again for a permission just refused is up to the traveller.
      if (unavailable == LocationUnavailable.serviceOff) _lostLocation();
    });
  }

  void _onFix(GeoFix fix) {
    if (isClosed || state.status != DriveStatus.driving) return;
    _dropExpired();
    final DriveUpdate? update = _guide?.advance(fix, _clock());
    if (update == null) {
      _warnImprecise(fix);
      return;
    }
    final bool first = _lastFix == null;
    _lastFix = fix;
    _apply(update);
    if (!first || state.status != DriveStatus.driving) return;
    unawaited(_loadReports());
    // Planned for another time, or a while ago: the traffic is not today's.
    final DateTime? since = _routeSince;
    if (state.request?.departure != null ||
        (since != null && _clock().difference(since) >= _trafficEvery)) {
      unawaited(_plan(reroute: false));
    }
  }

  /// With only an approximate location (an iOS and Android permission option)
  /// no fix is ever good enough: says so instead of waiting forever.
  void _warnImprecise(GeoFix fix) {
    if (_warnedImprecise || _lastFix != null) return;
    if (fix.accuracy < _approximateAccuracy) return;
    _warnedImprecise = true;
    emit(
      state.copyWith(
        message: () =>
            'Tu ubicación es aproximada. Activa la ubicación precisa para '
            'Roadway en los ajustes del dispositivo.',
      ),
    );
  }

  /// Shows [update], on a new [route] if given.
  void _apply(DriveUpdate update, {RouteOption? route}) {
    if (update.arrived) {
      _halt();
      _questions.close();
      emit(
        state.copyWith(
          status: DriveStatus.arrived,
          route: route == null ? null : () => route,
          pose: () => update.pose,
          progress: () => update.progress,
          alert: () => null,
          toVerify: () => null,
          rerouting: false,
          locationUnavailable: () => null,
        ),
      );
      return;
    }
    if (update.onRoute) _backOnRoute();
    _offRoute = update.offRoute;
    final RoadReport? question = _questions.next(
      position: update.pose.position,
      reports: state.reports,
      passed: update.passed,
    );
    emit(
      state.copyWith(
        route: route == null ? null : () => route,
        pose: () => update.pose,
        progress: () => update.progress,
        alert: () => update.alert,
        toVerify: () => question,
        rerouting: update.onRoute || route != null ? false : state.rerouting,
        locationUnavailable: () => null,
      ),
    );
    if (_offRoute) _reroute();
  }

  /// Asks for a route from here, unless one is on its way or was just given.
  void _reroute() {
    final GeoPoint? position = state.pose?.position;
    if (position == null || _rerouteTimer != null) return;
    final GeoPoint? last = _reroutedFrom;
    if (last != null && RouteLine.metres(last, position) < _rerouteDistance) {
      return;
    }
    emit(state.copyWith(rerouting: true));
    unawaited(_plan(reroute: true));
  }

  /// Plans again from the vehicle. A driver on the route keeps it, with the
  /// new traffic; one who left it takes the quickest.
  Future<void> _plan({required bool reroute}) async {
    final GeoPoint? position = state.pose?.position;
    final TripPlanRequest? request = state.request;
    if (_planning ||
        position == null ||
        request == null ||
        state.status != DriveStatus.driving) {
      return;
    }
    final int generation = _generation;
    _planning = true;
    List<RouteOption>? routes;
    try {
      routes = await _usecase.routesFrom(position, request);
    } on Object {
      // Without a new route, the drive goes on with the one it has.
    }
    if (_stale(generation)) return;
    _planning = false;
    if (state.status != DriveStatus.driving) return;
    if (!_offRoute) {
      final RouteOption? same = routes == null
          ? null
          : _guide?.sameRoute(routes);
      if (same != null) _replace(same);
    } else if (!reroute) {
      // Left the route while asking about traffic: that answer is from
      // before.
      _reroute();
    } else if (routes == null) {
      _retryReroute();
    } else {
      _reroutedFrom = position;
      _backOnRoute();
      _replace(DriveUsecase.quickest(routes));
      unawaited(_loadCameras());
      unawaited(_loadReports());
    }
  }

  void _retryReroute() {
    final Duration wait = _retryAfter * (1 << _failedReroutes);
    if (_failedReroutes < 4) _failedReroutes++;
    _rerouteTimer = Timer(wait, () {
      _rerouteTimer = null;
      if (_offRoute) _reroute();
    });
  }

  /// Goes on along [route], from where the vehicle is.
  void _replace(RouteOption route) {
    final DriveGuide guide = DriveGuide(route, previous: _guide)
      ..place(state.cameras, state.reports);
    _guide = guide;
    _routeSince = _clock();
    final GeoFix? fix = _lastFix;
    final DriveUpdate? update = fix == null
        ? null
        : guide.advance(fix, _clock());
    if (update != null) _apply(update, route: route);
  }

  Future<void> _loadCameras() async {
    final List<GeoPoint>? path = state.route?.path;
    if (path == null || path.length < 2) return;
    final int generation = _generation;
    final int asked = ++_camerasAsked;
    _camerasPending = false;
    try {
      final List<SpeedCamera> cameras = await _usecase.cameras(path);
      if (_stale(generation) || asked != _camerasAsked) return;
      emit(state.copyWith(cameras: cameras));
      _guide?.place(state.cameras, state.reports);
    } on DriveFailure catch (failure) {
      if (_stale(generation) || asked != _camerasAsked) return;
      _camerasPending = failure.reason != DriveFailureReason.disabled;
    }
  }

  Future<void> _loadReports() async {
    final List<GeoPoint>? area = _guide?.ahead;
    if (area == null || area.isEmpty || _reportsDisabled) return;
    final int generation = _generation;
    final int asked = ++_reportsAsked;
    try {
      final RoadReports reports = await _usecase.reports(
        area: area,
        position: state.pose?.position ?? area.first,
      );
      // An older answer can arrive after a newer one.
      if (_stale(generation) || asked < _reportsShown) return;
      _reportsShown = asked;
      emit(state.copyWith(reports: reports.current(_clock())));
      _guide?.place(state.cameras, state.reports);
    } on DriveFailure catch (failure) {
      if (_stale(generation)) return;
      if (failure.reason == DriveFailureReason.disabled) {
        _reportsDisabled = true;
      }
    }
  }

  /// Takes down a report that no longer exists, and ignores the answers asked
  /// for before knowing it.
  void _drop(String id) {
    _reportsShown = _reportsAsked + 1;
    emit(state.copyWith(reports: state.reports.current(_clock(), gone: id)));
    _guide?.place(state.cameras, state.reports);
  }

  void _dropExpired() {
    final DateTime now = _clock();
    final RoadReports reports = state.reports.current(now);
    if (state.toVerify?.isExpired(now) ?? false) _questions.close();
    if (identical(reports, state.reports)) return;
    emit(state.copyWith(reports: reports));
    _guide?.place(state.cameras, state.reports);
  }

  /// Shows the traveller's own [report] without waiting for the next poll.
  void _show(RoadReport report, {required String message}) {
    final RoadReports reports = state.reports;
    emit(
      state.copyWith(
        reportStatus: Status.ready,
        message: () => message,
        reports: report.mine || report.confirmed
            ? RoadReports(
                visible: <RoadReport>[
                  for (final RoadReport other in reports.visible)
                    if (other.id != report.id) other,
                  report,
                ],
                toVerify: reports.toVerify,
              )
            : null,
      ),
    );
    _guide?.place(state.cameras, state.reports);
  }

  static String _reportMessage(DriveFailure failure) =>
      switch (failure.reason) {
        DriveFailureReason.offline =>
          'Sin conexión. No pudimos enviar tu reporte.',
        DriveFailureReason.disabled =>
          'Los reportes aún no están disponibles en este servidor.',
        DriveFailureReason.limitReached =>
          'Has enviado muchos reportes seguidos. Inténtalo más tarde.',
        DriveFailureReason.tooFar =>
          'Estás demasiado lejos para reportar esta novedad.',
        DriveFailureReason.unavailable =>
          'No pudimos enviar tu reporte. Inténtalo en un momento.',
      };

  static String _voteMessage(DriveFailure failure) => switch (failure.reason) {
    DriveFailureReason.offline =>
      'Sin conexión. No pudimos enviar tu respuesta.',
    DriveFailureReason.disabled =>
      'Los reportes aún no están disponibles en este servidor.',
    DriveFailureReason.limitReached =>
      'Has enviado muchas respuestas seguidas. Inténtalo más tarde.',
    DriveFailureReason.tooFar =>
      'Ya estás demasiado lejos para confirmar esta novedad.',
    DriveFailureReason.unavailable => 'No pudimos enviar tu respuesta.',
  };

  @override
  Future<void> close() {
    _reset();
    return super.close();
  }
}
