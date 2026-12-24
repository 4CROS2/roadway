import 'dart:async';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/weather/domain/entity/sky_scene.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_report.dart';
import 'package:roadway/src/features/weather/domain/repository/weather_repository.dart';

part 'weather_state.dart';

/// The live weather where the traveller is, and the sky it paints.
///
/// Fetches when the first position arrives and again when the traveller
/// moves [refetchDistanceKm] away; otherwise refreshes when the API says it
/// will have newer data. The sky follows the clock in between (sunset, moon).
///
/// Positions come from [positions] (the device, wired in the injection
/// container) or from [locate]; the subscription ends with [close].
class WeatherCubit extends Cubit<WeatherState> {
  WeatherCubit({
    required this._repository,
    Stream<GeoPoint>? positions,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(WeatherState(scene: SkyScene.at(now: (clock ?? DateTime.now)()))) {
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => _repaint());
    _positions = positions?.listen(
      locate,
      onError: (Object _) {
        // Keep the last position; the next fix resumes the weather.
      },
    );
  }

  final WeatherRepository _repository;
  final DateTime Function() _clock;

  /// Moving this far from the last report asks for a new one.
  static const double refetchDistanceKm = 3;

  /// Waits after a failure: doubles from a minute up to ten.
  static const Duration _firstRetry = Duration(minutes: 1);
  static const Duration _lastRetry = Duration(minutes: 10);

  late final Timer _tick;
  StreamSubscription<GeoPoint>? _positions;
  Timer? _refresh;
  GeoPoint? _position;
  GeoPoint? _reportedAt;
  Duration _retry = _firstRetry;
  bool _loading = false;

  /// The traveller's latest position.
  void locate(GeoPoint position) {
    if (isClosed) return;
    _position = position;
    final GeoPoint? reportedAt = _reportedAt;
    if (reportedAt == null ||
        _distanceKm(reportedAt, position) > refetchDistanceKm) {
      unawaited(_fetch());
    } else {
      _repaint();
    }
  }

  Future<void> _fetch() async {
    final GeoPoint? position = _position;
    if (position == null || _loading || isClosed) return;
    _loading = true;
    _refresh?.cancel();
    try {
      final WeatherReport report = await _repository.at(position);
      final WeatherNow weather = report.current;
      if (isClosed) return;
      _reportedAt = position;
      _retry = _firstRetry;
      emit(
        state.copyWith(
          weather: weather,
          scene: SkyScene.at(
            now: _clock(),
            weather: weather,
            position: position,
          ),
        ),
      );
      final Duration wait = weather.nextUpdateAt.difference(_clock());
      _schedule(wait < _firstRetry ? _firstRetry : wait);
    } on WeatherUnavailable {
      if (isClosed) return;
      // Keep the last report; the sky still follows the clock.
      _repaint();
      _schedule(_retry);
      final Duration doubled = _retry * 2;
      _retry = doubled > _lastRetry ? _lastRetry : doubled;
    } finally {
      _loading = false;
    }
  }

  void _schedule(Duration wait) {
    _refresh?.cancel();
    _refresh = Timer(wait, () => unawaited(_fetch()));
  }

  void _repaint() {
    if (isClosed) return;
    emit(
      state.copyWith(
        scene: SkyScene.at(
          now: _clock(),
          weather: state.weather,
          position: _position,
        ),
      ),
    );
  }

  static double _distanceKm(GeoPoint a, GeoPoint b) {
    const double rad = math.pi / 180;
    final double dLat = (b.latitude - a.latitude) * rad;
    final double dLon = (b.longitude - a.longitude) * rad;
    final double h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(a.latitude * rad) *
            math.cos(b.latitude * rad) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * 6371 * math.asin(math.sqrt(h));
  }

  @override
  Future<void> close() async {
    _tick.cancel();
    _refresh?.cancel();
    await _positions?.cancel();
    return super.close();
  }
}
