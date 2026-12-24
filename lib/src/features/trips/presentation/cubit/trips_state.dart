part of 'trips_cubit.dart';

enum TripsStatus { loading, ready, failure, disabled }

final class TripsState extends Equatable {
  const TripsState({
    this.status = TripsStatus.loading,
    this.trips = const <SavedTrip>[],
    this.refreshing = false,
    this.message,
  });

  final TripsStatus status;

  /// Newest departure first.
  final List<SavedTrip> trips;

  /// Reloading while the list stays on screen.
  final bool refreshing;

  /// What went wrong, ready to show (a failed load or delete).
  final String? message;

  /// Ahead or under way, soonest first.
  List<SavedTrip> upcoming(DateTime now) =>
      trips.where((SavedTrip trip) => trip.isUpcoming(now)).toList()..sort(
        (SavedTrip a, SavedTrip b) => a.departure.compareTo(b.departure),
      );

  /// Over, most recent first.
  List<SavedTrip> past(DateTime now) =>
      trips.where((SavedTrip trip) => !trip.isUpcoming(now)).toList();

  TripsState copyWith({
    TripsStatus? status,
    List<SavedTrip>? trips,
    bool? refreshing,
    ValueGetter<String?>? message,
  }) => TripsState(
    status: status ?? this.status,
    trips: trips ?? this.trips,
    refreshing: refreshing ?? this.refreshing,
    message: message != null ? message() : this.message,
  );

  @override
  List<Object?> get props => <Object?>[status, trips, refreshing, message];
}
