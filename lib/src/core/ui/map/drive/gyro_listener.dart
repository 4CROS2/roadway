import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:roadway/src/core/ui/map/drive/gyro_look.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Feeds a [GyroLook] from the device's sensors while it is on.
final class GyroListener {
  GyroListener(this._look, {required this.onTurned});

  final GyroLook _look;

  /// The device moved.
  final VoidCallback onTurned;

  StreamSubscription<GyroscopeEvent>? _rotation;
  StreamSubscription<AccelerometerEvent>? _gravity;
  DateTime? _last;

  bool get isOn => _rotation != null;

  void start() {
    if (isOn) return;
    _last = null;
    // Without the sensor the stream answers with an error: the map then just
    // stays put.
    _gravity =
        accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval)
            .listen(
              (AccelerometerEvent e) => _look.addGravity(e.x, e.y, e.z),
              onError: _ignore,
            );
    _rotation = gyroscopeEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen(_turned, onError: _ignore);
  }

  /// Stops listening; the view glides back to the centre.
  void stop() {
    if (!isOn) return;
    unawaited(_rotation?.cancel());
    unawaited(_gravity?.cancel());
    _rotation = null;
    _gravity = null;
    _look.release();
    onTurned();
  }

  void _turned(GyroscopeEvent event) {
    final DateTime? last = _last;
    _last = event.timestamp;
    if (last == null) return;
    final double dt =
        event.timestamp.difference(last).inMicroseconds /
        Duration.microsecondsPerSecond;
    if (dt <= 0 || dt > 0.2) return;
    _look.addRotation(event.x, event.y, event.z, dt);
    if (!_look.isSettled) onTurned();
  }

  static void _ignore(Object error) =>
      debugPrint('DriveMap: motion sensor unavailable: $error');
}
