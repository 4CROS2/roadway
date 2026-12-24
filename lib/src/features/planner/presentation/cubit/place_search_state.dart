part of 'place_search_cubit.dart';

enum PlaceSearchStatus { idle, loading, loaded, failure }

final class PlaceSearchState extends Equatable {
  const PlaceSearchState({
    this.query = '',
    this.status = PlaceSearchStatus.idle,
    this.results = const <PlannerPlace>[],
    this.offline = false,
  });

  final String query;
  final PlaceSearchStatus status;
  final List<PlannerPlace> results;

  /// Whether the last failure was the connection.
  final bool offline;

  bool get empty => status == PlaceSearchStatus.loaded && results.isEmpty;

  PlaceSearchState copyWith({
    String? query,
    PlaceSearchStatus? status,
    List<PlannerPlace>? results,
    bool? offline,
  }) => PlaceSearchState(
    query: query ?? this.query,
    status: status ?? this.status,
    results: results ?? this.results,
    offline: offline ?? this.offline,
  );

  @override
  List<Object?> get props => <Object?>[query, status, results, offline];
}
