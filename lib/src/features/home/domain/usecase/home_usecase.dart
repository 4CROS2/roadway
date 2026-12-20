import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/home/domain/repository/home_repository.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_progress.dart';

class HomeUsecase {
  const new({required this._repository});

  final HomeRepository _repository;

  Future<HomeSnapshot> load() => _repository.load();

  /// Progress of the active trip for the traveller's vehicle, or null when no
  /// trip is in progress.
  TripProgress? progressOf(HomeSnapshot snapshot) {
    final Trip? trip = snapshot.activeTrip;
    return trip == null ? null : TripProgress.of(trip, snapshot.vehicle);
  }
}
