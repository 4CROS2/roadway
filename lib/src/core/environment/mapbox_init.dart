import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:roadway/src/core/environment/environment.dart';

/// Hands the Mapbox token to the native SDK. Without a token the app still
/// runs; maps fall back to the procedural relief.
void initializeMapbox(Environment environment) {
  final String token = environment.mapboxAccessToken.trim();
  if (token.isNotEmpty) MapboxOptions.setAccessToken(token);
}
