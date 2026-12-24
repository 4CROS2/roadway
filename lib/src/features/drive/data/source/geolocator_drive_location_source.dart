import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_location_source.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';

/// Navigation-grade fixes, only while the app is in the foreground.
///
/// Geolocator keeps one position stream for the whole app, with the settings
/// of its first listener. So [_hold] makes the others let go of it before
/// following, and [_release] gives it back afterwards.
final class GeolocatorDriveLocationSource implements DriveLocationSource {
  GeolocatorDriveLocationSource({required this._hold, required this._release});

  final Future<void> Function() _hold;
  final Future<void> Function() _release;
  int _followers = 0;

  @override
  Stream<GeoFix> follow() async* {
    _followers++;
    try {
      await _hold();
      yield* _fixes();
    } finally {
      _followers--;
      if (_followers == 0) unawaited(_release());
    }
  }

  static Stream<GeoFix> _fixes() =>
      Geolocator.getPositionStream(locationSettings: _settings).map(
        (Position p) => GeoFix(
          position: GeoPoint(p.latitude, p.longitude),
          heading: p.heading >= 0 ? p.heading : null,
          speed: p.speed > 0 ? p.speed : 0,
          accuracy: p.accuracy,
        ),
      );

  static LocationSettings get _settings => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => AppleSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      activityType: ActivityType.automotiveNavigation,
      allowBackgroundLocationUpdates: false,
    ),
    TargetPlatform.android => AndroidSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      intervalDuration: const Duration(seconds: 1),
    ),
    _ => const LocationSettings(accuracy: LocationAccuracy.bestForNavigation),
  };
}
