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

  /// Asks for permission if needed and starts following the device. Calling
  /// it again after a refusal asks again.
  Future<void> start() async {
    if (_subscription != null) return;
    final LocationUnavailable? unavailable = await _usecase.ensurePermission();
    if (isClosed) return;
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

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
