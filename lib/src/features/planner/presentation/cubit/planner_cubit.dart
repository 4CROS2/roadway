import 'package:roadway/src/core/state/status.dart';

import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/state/value_getter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

part 'planner_state.dart';

/// The trip planner: where from and to, one way or round trip and when,
/// then the costed routes for the traveller's vehicle, and saving the trip.
///
/// Changing the trip drops results that no longer match it; an answer that
/// arrives after such a change is ignored.
class PlannerCubit extends Cubit<PlannerState> {
  PlannerCubit({
    required this._repository,
    required this._vehicle,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const PlannerState());

  final PlannerRepository _repository;

  /// The traveller's vehicle, if any.
  final Future<Vehicle?> Function() _vehicle;
  final DateTime Function() _clock;

  /// How far ahead a trip can be planned.
  static const Duration maxAhead = Duration(days: 365);

  /// A departure this far in the past still counts as now.
  static const Duration _grace = Duration(minutes: 5);

  GeoPoint? _position;
  bool _loadingVehicle = false;
  int _generation = 0;

  DateTime get _now => _clock();

  /// Loads the vehicle the first time the planner opens.
  Future<void> start() async {
    if (state.vehicleLoaded || _loadingVehicle) return;
    _loadingVehicle = true;
    Vehicle? vehicle;
    try {
      vehicle = await _vehicle();
    } on Object {
      vehicle = null;
    } finally {
      _loadingVehicle = false;
    }
    if (isClosed) return;
    _settle(state.copyWith(vehicle: () => vehicle, vehicleLoaded: true));
  }

  /// The traveller's latest position. Starts the trip there unless another
  /// origin was picked; results already shown are kept.
  void locate(GeoPoint position) {
    _position = position;
    if (!state.followsLocation) return;
    if (state.origin != null && state.status != PlannerStatus.editing) return;
    _settle(
      state.copyWith(
        origin: () => PlannerPlace.current(position),
        locationDenied: false,
      ),
    );
  }

  /// The device will not share its position.
  void locationUnavailable() {
    if (state.locationDenied) return;
    _settle(state.copyWith(locationDenied: true));
  }

  void chooseOrigin(PlannerPlace place) {
    if (place.isCurrent) return useCurrentLocation();
    _edit(state.copyWith(origin: () => place, followsLocation: false));
  }

  /// Starts the trip at the traveller's position again.
  void useCurrentLocation() {
    final GeoPoint? position = _position;
    _edit(
      state.copyWith(
        followsLocation: true,
        origin: () => position == null ? null : PlannerPlace.current(position),
      ),
    );
  }

  void chooseDestination(PlannerPlace place) =>
      _edit(state.copyWith(destination: () => place));

  /// Trades origin and destination.
  void swap() {
    final PlannerPlace? origin = state.origin;
    final PlannerPlace? destination = state.destination;
    if (destination == null) return;
    _edit(
      state.copyWith(
        origin: () => destination,
        destination: () => origin,
        followsLocation: destination.isCurrent,
      ),
    );
  }

  void setKind(TripKind kind) {
    if (kind == state.kind) return;
    DateTime? back = state.returnAt;
    if (kind == TripKind.roundTrip && back == null) {
      // Two days later, mid-afternoon: a weekend away.
      final DateTime from = state.departure ?? _now;
      back = DateTime(from.year, from.month, from.day + 2, 16);
    }
    _edit(state.copyWith(kind: kind, returnAt: () => back));
  }

  /// Sets when the trip leaves; null leaves now. A return that would no
  /// longer come after it moves to a day later.
  void setDeparture(DateTime? departure) {
    DateTime? back = state.returnAt;
    final DateTime from = departure ?? _now;
    if (back != null && !back.isAfter(from)) {
      back = from.add(const Duration(days: 1));
    }
    _edit(state.copyWith(departure: () => departure, returnAt: () => back));
  }

  void setReturn(DateTime returnAt) =>
      _edit(state.copyWith(returnAt: () => returnAt));

  /// Loads a trip planned before (a saved one) and plans it again, with
  /// today's traffic and weather. A departure already past leaves now,
  /// keeping the same time away on a round trip.
  Future<void> replan({
    required PlannerPlace origin,
    required PlannerPlace destination,
    required TripKind kind,
    DateTime? departure,
    DateTime? returnAt,
  }) {
    final DateTime at = _now;
    final bool past = departure == null || !departure.isAfter(at);
    DateTime? back;
    if (kind == TripKind.roundTrip) {
      final Duration away = returnAt != null && departure != null
          ? returnAt.difference(departure)
          : const Duration(days: 2);
      back = past ? at.add(away) : returnAt;
    }
    _edit(
      state.copyWith(
        origin: () => origin,
        followsLocation: false,
        destination: () => destination,
        kind: kind,
        departure: () => past ? null : departure,
        returnAt: () => back,
      ),
    );
    return plan();
  }

  /// Plans the trip, or shows what is missing.
  Future<void> plan() async {
    final Map<PlannerField, String> errors = validate(state, _now);
    if (errors.isNotEmpty) {
      emit(state.copyWith(errors: errors, attempted: true));
      return;
    }
    final int generation = ++_generation;
    emit(
      state.copyWith(
        errors: errors,
        attempted: true,
        status: PlannerStatus.planning,
        plan: () => null,
        failure: () => null,
        failureMessage: () => null,
        saveStatus: Status.initial,
        saveMessage: () => null,
      ),
    );
    final DateTime? departure = state.departure;
    try {
      final TripPlan plan = await _repository.plan(
        TripPlanRequest(
          origin: state.origin!,
          destination: state.destination!,
          vehicle: state.vehicle!,
          // A departure a few minutes ago leaves now.
          departure: departure != null && departure.isAfter(_now)
              ? departure
              : null,
          returnAt: state.kind == TripKind.roundTrip ? state.returnAt : null,
        ),
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: PlannerStatus.planned,
          plan: () => plan,
          outboundIndex: 0,
          returnIndex: 0,
          showingReturn: false,
        ),
      );
    } on PlannerFailure catch (failure) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: PlannerStatus.failure,
          failure: () => failure.reason,
          failureMessage: () => planFailureMessage(failure),
        ),
      );
    }
  }

  void selectOption(int index) {
    final LegPlan? leg = state.shownLeg;
    if (leg == null || index < 0 || index >= leg.options.length) return;
    emit(
      state.showingReturn
          ? state.copyWith(returnIndex: index, saveStatus: Status.initial)
          : state.copyWith(outboundIndex: index, saveStatus: Status.initial),
    );
  }

  /// Shows the drive there or, on a round trip, the drive back.
  void showReturn(bool showReturn) {
    if (showReturn && state.plan?.inbound == null) return;
    emit(state.copyWith(showingReturn: showReturn));
  }

  /// Saves the planned trip with the chosen routes.
  Future<void> save() async {
    final TripPlan? plan = state.plan;
    final RouteOption? there = state.chosenOutbound;
    if (plan == null || there == null || state.saveStatus == Status.loading) {
      return;
    }
    if (state.saveStatus == Status.ready) return;
    final int generation = _generation;
    emit(state.copyWith(saveStatus: Status.loading, saveMessage: () => null));
    try {
      await _repository.save(
        TripDraft(
          origin: state.origin!,
          destination: state.destination!,
          kind: state.kind,
          departure: state.departure ?? plan.outbound.departure,
          returnAt: state.kind == TripKind.roundTrip
              ? plan.inbound?.departure ?? state.returnAt
              : null,
          route: there.summary,
          distance: there.distance,
          duration: there.duration,
          cost: state.totalCost!,
        ),
      );
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          saveStatus: Status.ready,
          saveMessage: () => 'Guardamos tu viaje a ${state.destination!.name}.',
        ),
      );
    } on PlannerFailure catch (failure) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          saveStatus: Status.failure,
          saveMessage: () => saveFailureMessage(failure),
        ),
      );
    }
  }

  /// Applies a change to the trip: results no longer match it.
  void _edit(PlannerState next) {
    _generation++;
    _settle(
      next.copyWith(
        status: PlannerStatus.editing,
        plan: () => null,
        failure: () => null,
        failureMessage: () => null,
        outboundIndex: 0,
        returnIndex: 0,
        showingReturn: false,
        saveStatus: Status.initial,
        saveMessage: () => null,
      ),
    );
  }

  void _settle(PlannerState next) {
    if (isClosed) return;
    emit(next.copyWith(errors: validate(next, _now)));
  }

  /// What is wrong with the trip in [state] at [now], in Spanish.
  static Map<PlannerField, String> validate(PlannerState state, DateTime now) {
    final Map<PlannerField, String> errors = <PlannerField, String>{};
    final PlannerPlace? origin = state.origin;
    final PlannerPlace? destination = state.destination;
    if (origin == null) {
      errors[PlannerField.origin] =
          state.followsLocation && !state.locationDenied
          ? 'Buscando tu ubicación… o elige desde dónde sales.'
          : 'Elige desde dónde sales.';
    }
    if (destination == null) {
      errors[PlannerField.destination] = 'Elige a dónde vas.';
    } else if (origin != null &&
        _distanceM(origin.point, destination.point) < 200) {
      errors[PlannerField.destination] =
          'El destino es el mismo lugar de salida.';
    }

    final DateTime last = now.add(maxAhead);
    final DateTime? departure = state.departure;
    if (departure != null) {
      if (departure.isBefore(now.subtract(_grace))) {
        errors[PlannerField.departure] = 'La salida ya pasó. Elige otra hora.';
      } else if (departure.isAfter(last)) {
        errors[PlannerField.departure] =
            'Puedes planear hasta un año adelante.';
      }
    }
    if (state.kind == TripKind.roundTrip) {
      final DateTime? back = state.returnAt;
      if (back == null) {
        errors[PlannerField.returnAt] = 'Elige cuándo regresas.';
      } else if (!back.isAfter(departure ?? now)) {
        errors[PlannerField.returnAt] =
            'El regreso debe ser después de la salida.';
      } else if (back.isAfter(last)) {
        errors[PlannerField.returnAt] =
            'El regreso debe estar dentro del próximo año.';
      }
    }
    if (state.vehicleLoaded && state.vehicle == null) {
      errors[PlannerField.vehicle] =
          'Registra tu vehículo en Perfil para calcular consumo y costos.';
    } else if (!state.vehicleLoaded) {
      errors[PlannerField.vehicle] = 'Cargando tu vehículo…';
    }
    return errors;
  }

  static String planFailureMessage(PlannerFailure failure) =>
      switch (failure.reason) {
        PlannerFailureReason.offline =>
          'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
        PlannerFailureReason.noRoute =>
          'No encontramos una ruta por carretera entre estos lugares.',
        PlannerFailureReason.invalid => switch (failure.field) {
          'departure' || 'return' => 'Revisa las fechas del viaje.',
          'destination' => 'El origen y el destino son el mismo lugar.',
          final String field when field.startsWith('vehicle') =>
            'Revisa los datos de tu vehículo en Perfil.',
          _ => 'Revisa los datos del viaje.',
        },
        _ => 'No pudimos calcular las rutas ahora. Inténtalo en un momento.',
      };

  static String saveFailureMessage(PlannerFailure failure) =>
      switch (failure.reason) {
        PlannerFailureReason.tripsDisabled =>
          'Guardar viajes aún no está disponible. Tu plan sigue aquí.',
        PlannerFailureReason.limitReached =>
          'Llegaste al máximo de viajes guardados. Borra alguno para '
              'guardar este.',
        PlannerFailureReason.offline =>
          'Sin conexión. No pudimos guardar el viaje.',
        PlannerFailureReason.invalid =>
          'No pudimos guardar el viaje: revisa las fechas.',
        _ => 'No pudimos guardar el viaje. Inténtalo de nuevo.',
      };

  static double _distanceM(GeoPoint a, GeoPoint b) {
    const double rad = math.pi / 180;
    final double dLat = (b.latitude - a.latitude) * rad;
    final double dLon = (b.longitude - a.longitude) * rad;
    final double h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(a.latitude * rad) *
            math.cos(b.latitude * rad) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * 6371000 * math.asin(math.min(1, math.sqrt(h)));
  }
}
