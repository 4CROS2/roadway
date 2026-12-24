import 'package:roadway/src/core/state/status.dart';

import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';

part 'place_search_state.dart';

/// Finds places as the traveller types: waits for a pause ([_debounce]) and
/// keeps only the answer to the latest text.
class PlaceSearchCubit extends Cubit<PlaceSearchState> {
  PlaceSearchCubit({
    required this._repository,
    this._near,
    this._debounce = const Duration(milliseconds: 350),
  }) : super(const PlaceSearchState());

  final PlannerRepository _repository;

  /// Where the traveller is, so nearer places rank first.
  final GeoPoint? _near;
  final Duration _debounce;

  /// Shortest text worth searching.
  static const int minLength = 2;

  Timer? _timer;
  int _generation = 0;

  void changed(String text) {
    final String query = text.trim();
    _timer?.cancel();
    _generation++;
    if (query.length < minLength) {
      emit(
        state.copyWith(
          query: query,
          status: Status.initial,
          results: const <PlannerPlace>[],
        ),
      );
      return;
    }
    emit(state.copyWith(query: query, status: Status.loading));
    final int generation = _generation;
    _timer = Timer(_debounce, () => unawaited(_search(query, generation)));
  }

  /// Searches the current text again, after a failure.
  void retry() {
    if (state.query.length < minLength) return;
    _timer?.cancel();
    final int generation = ++_generation;
    emit(state.copyWith(status: Status.loading));
    unawaited(_search(state.query, generation));
  }

  Future<void> _search(String query, int generation) async {
    try {
      final List<PlannerPlace> places = await _repository.search(
        query,
        near: _near,
      );
      if (isClosed || generation != _generation) return;
      emit(state.copyWith(status: Status.ready, results: places));
    } on PlannerFailure catch (failure) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: Status.failure,
          results: const <PlannerPlace>[],
          offline: failure.reason == PlannerFailureReason.offline,
        ),
      );
    }
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
