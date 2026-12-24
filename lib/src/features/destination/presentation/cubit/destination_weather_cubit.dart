import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show ValueGetter;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_report.dart';
import 'package:roadway/src/features/weather/domain/repository/weather_repository.dart';

part 'destination_weather_state.dart';

/// The forecast at a destination, kept current while the page is open, and
/// the hour the traveller would arrive if they left now.
class DestinationWeatherCubit extends Cubit<DestinationWeatherState> {
  DestinationWeatherCubit({
    required this._repository,
    required this.position,
    required this.drive,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const DestinationWeatherState());

  final WeatherRepository _repository;
  final DateTime Function() _clock;

  final GeoPoint position;

  /// Driving time to the destination, without stops.
  final Duration drive;

  Timer? _refresh;

  /// Fetches the forecast; again when the API has newer data.
  Future<void> load() async {
    _refresh?.cancel();
    if (state.report == null) {
      emit(state.copyWith(status: DestinationWeatherStatus.loading));
    }
    try {
      final WeatherReport report = await _repository.at(position);
      if (isClosed) return;
      final DateTime now = _clock();
      final DateTime arrival = now.add(drive);
      emit(
        state.copyWith(
          status: DestinationWeatherStatus.ready,
          report: report,
          arrival: arrival,
          atArrival: () => report.at(arrival),
        ),
      );
      final Duration wait = report.current.nextUpdateAt.difference(now);
      _refresh = Timer(
        wait < const Duration(minutes: 1) ? const Duration(minutes: 1) : wait,
        () => unawaited(load()),
      );
    } on WeatherUnavailable catch (error) {
      if (isClosed) return;
      // A forecast already shown stays; it is at most a few minutes old.
      if (state.report == null) {
        emit(
          state.copyWith(
            status: DestinationWeatherStatus.unavailable,
            failure: () => error.detail,
          ),
        );
      }
    }
  }

  @override
  Future<void> close() {
    _refresh?.cancel();
    return super.close();
  }
}
