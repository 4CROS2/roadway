part of 'place_search_cubit.dart';

final class PlaceSearchState extends Equatable {
  const PlaceSearchState({
    this.query = '',
    this.status = Status.initial,
    this.results = const <PlannerPlace>[],
    this.offline = false,
  });

  final String query;
  final Status status;
  final List<PlannerPlace> results;

  /// Whether the last failure was the connection.
  final bool offline;

  bool get empty => status == Status.ready && results.isEmpty;

  PlaceSearchState copyWith({
    String? query,
    Status? status,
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
