import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meta/meta.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/location/domain/usecase/vehicle_location_usecase.dart';

part 'vehicle_location_state.dart';

/// Where the traveller's vehicle is right now: the device position, placed on
/// the nearest road or parking lot.
class VehicleLocationCubit extends Cubit<VehicleLocationState> {
  new({required this._usecase}) : super(const VehicleLocationPending());

  final VehicleLocationUsecase _usecase;
  StreamSubscription<VehicleSpot>? _subscription;
  bool _started = false;
  bool _paused = false;

  /// Asks for permission if needed and starts following the device. Calling
  /// it again after a refusal asks again.
  Future<void> start() async {
    _started = true;
    if (_subscription != null || _paused) return;
    final LocationUnavailable? unavailable = await _usecase.ensurePermission();
    if (isClosed || _paused || _subscription != null) return;
    if (unavailable != null) {
      emit(VehicleLocationUnavailable(unavailable));
      return;
    }
    _subscription = _usecase.watch().listen(
      (VehicleSpot spot) => emit(VehicleLocated(spot)),
      onError: (Object _) {
        // Keep the last spot; the stream resumes with the next fix.
      },
    );
  }

  /// Lets go of the device's position, keeping the last spot: only one
  /// listener at a time decides how precise it is, and a drive needs more.
  Future<void> pause() async {
    _paused = true;
    final StreamSubscription<VehicleSpot>? subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  /// Follows the device again after [pause], if it was.
  Future<void> resume() async {
    if (!_paused) return;
    _paused = false;
    if (_started && !isClosed) await start();
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
