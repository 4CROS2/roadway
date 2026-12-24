import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show ValueGetter;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/features/trips/domain/entity/saved_trip.dart';
import 'package:roadway/src/features/trips/domain/repository/trips_repository.dart';

part 'trips_state.dart';

/// The traveller's saved trips, split into upcoming and past. Reloads when
/// [saved] reports a new trip (the planner saved one).
class TripsCubit extends Cubit<TripsState> {
  TripsCubit({
    required this._repository,
    Stream<void>? saved,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const TripsState()) {
    _saved = saved?.listen((_) => unawaited(load()));
  }

  final TripsRepository _repository;
  final DateTime Function() _clock;
  StreamSubscription<void>? _saved;

  DateTime get now => _clock();

  /// Loads the trips; with some already shown, refreshes them in place.
  Future<void> load() async {
    final bool shown = state.status == TripsStatus.ready;
    emit(
      shown
          ? state.copyWith(refreshing: true, message: () => null)
          : state.copyWith(status: TripsStatus.loading, message: () => null),
    );
    try {
      final List<SavedTrip> trips = await _repository.list();
      if (isClosed) return;
      emit(
        state.copyWith(
          status: TripsStatus.ready,
          trips: trips,
          refreshing: false,
        ),
      );
    } on TripsFailure catch (failure) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: failure.reason == TripsFailureReason.disabled
              ? TripsStatus.disabled
              : shown
              ? TripsStatus.ready
              : TripsStatus.failure,
          refreshing: false,
          message: () => _message(failure),
        ),
      );
    }
  }

  /// Removes a trip at once and puts it back if the server refuses.
  Future<void> delete(SavedTrip trip) async {
    final List<SavedTrip> before = state.trips;
    emit(
      state.copyWith(
        trips: before.where((SavedTrip t) => t.id != trip.id).toList(),
        message: () => null,
      ),
    );
    try {
      await _repository.delete(trip.id);
    } on TripsFailure catch (failure) {
      if (isClosed || failure.reason == TripsFailureReason.notFound) return;
      emit(state.copyWith(trips: before, message: () => _message(failure)));
    }
  }

  static String _message(TripsFailure failure) => switch (failure.reason) {
    TripsFailureReason.offline =>
      'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
    TripsFailureReason.disabled =>
      'Guardar viajes aún no está disponible en este servidor.',
    TripsFailureReason.notFound => 'Ese viaje ya no existe.',
    TripsFailureReason.unavailable =>
      'No pudimos cargar tus viajes. Inténtalo en un momento.',
  };

  @override
  Future<void> close() async {
    await _saved?.cancel();
    return super.close();
  }
}
