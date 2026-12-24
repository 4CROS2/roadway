import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/state/value_getter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/domain/repository/places_repository.dart';

part 'places_state.dart';

/// Places of one category around the traveller, a given point (a
/// destination) or a spot of the map: the search, its radius, the place in
/// focus, and the offer to search where the map was moved.
class PlacesCubit extends Cubit<PlacesState> {
  PlacesCubit({
    required this._repository,
    required PlaceCategory category,
    required this._locate,
    GeoPoint? center,
    String? centerName,
  }) : super(
         PlacesState(
           category: category,
           radius: category.defaultRadius,
           center: center,
           centerName: centerName,
         ),
       );

  final PlacesRepository _repository;

  /// The traveller's position, or null when the device gives none.
  final Future<GeoPoint?> Function() _locate;

  /// Counts searches, so an answer that arrives after a newer search began
  /// is dropped.
  int _generation = 0;

  /// Moving the map less than this share of the radius does not offer a new
  /// search.
  static const double _moveThreshold = 0.35;

  /// Searches around the given center, or else around the traveller.
  Future<void> start() async {
    if (state.center != null) return _search();
    final int generation = ++_generation;
    emit(
      state.copyWith(
        status: PlacesStatus.locating,
        failure: () => null,
        searchArea: () => null,
      ),
    );
    final GeoPoint? position;
    try {
      position = await _locate();
    } on Object {
      if (_stale(generation)) return;
      return _fail(PlacesFailure.location);
    }
    if (_stale(generation)) return;
    if (position == null) return _fail(PlacesFailure.location);
    emit(state.copyWith(center: () => position, fromMap: false));
    return _search();
  }

  /// Tries the last failed step again.
  Future<void> retry() => start();

  /// Searches again with another radius.
  Future<void> changeRadius(int radius) async {
    if (radius == state.radius) return;
    emit(state.copyWith(radius: radius));
    if (state.center != null) return _search();
  }

  /// Puts a place in focus, or none.
  void select(String? id) {
    if (id == state.selectedId) return;
    emit(state.copyWith(selectedId: () => id));
  }

  /// The traveller moved the map to [center]: far enough away, offer to
  /// search there.
  void mapMoved(GeoPoint center) {
    final GeoPoint? searched = state.center;
    if (searched == null || state.isBusy) return;
    final bool far =
        distanceBetween(searched, center) > state.radius * _moveThreshold;
    final GeoPoint? area = far ? center : null;
    if (area != state.searchArea) emit(state.copyWith(searchArea: () => area));
  }

  /// Searches where the map was moved to.
  Future<void> searchArea() async {
    final GeoPoint? area = state.searchArea;
    if (area == null) return;
    emit(
      state.copyWith(
        center: () => area,
        centerName: () => null,
        fromMap: true,
        searchArea: () => null,
      ),
    );
    return _search();
  }

  /// Back to the traveller's position.
  Future<void> searchNearMe() async {
    emit(
      state.copyWith(
        center: () => null,
        centerName: () => null,
        fromMap: false,
        searchArea: () => null,
      ),
    );
    return start();
  }

  Future<void> _search() async {
    final GeoPoint? center = state.center;
    if (center == null) return start();
    final int generation = ++_generation;
    emit(
      state.copyWith(
        status: PlacesStatus.loading,
        failure: () => null,
        searchArea: () => null,
      ),
    );
    try {
      final PlaceSearch found = await _repository.nearby(
        category: state.category,
        center: center,
        radius: state.radius,
      );
      if (_stale(generation)) return;
      final bool keepSelection = found.places.any(
        (Place place) => place.id == state.selectedId,
      );
      emit(
        state.copyWith(
          status: PlacesStatus.success,
          places: found.places,
          attribution: found.attribution,
          selectedId: keepSelection ? null : () => null,
        ),
      );
    } on Object {
      if (_stale(generation)) return;
      _fail(PlacesFailure.unavailable);
    }
  }

  bool _stale(int generation) => isClosed || generation != _generation;

  void _fail(PlacesFailure failure) {
    emit(
      state.copyWith(
        status: PlacesStatus.failure,
        failure: () => failure,
        places: const <Place>[],
        selectedId: () => null,
      ),
    );
  }
}
