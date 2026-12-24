import 'package:roadway/src/features/trips/domain/entity/saved_trip.dart';

/// The traveller's saved trips. Every failure is thrown as a [TripsFailure].
abstract interface class TripsRepository {
  /// Newest departure first.
  Future<List<SavedTrip>> list();

  Future<void> delete(String id);
}

enum TripsFailureReason {
  /// No connection, or it timed out.
  offline,

  /// The server could not answer now.
  unavailable,

  /// This server does not save trips.
  disabled,

  /// The trip no longer exists.
  notFound,
}

final class TripsFailure implements Exception {
  const TripsFailure(this.reason, [this.detail = '']);

  final TripsFailureReason reason;
  final String detail;

  @override
  String toString() => 'TripsFailure(${reason.name}): $detail';
}
