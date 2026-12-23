import 'package:flutter/foundation.dart';

class Environment {
  static const Environment _instance = Environment._internal();

  const Environment._internal();

  factory Environment() => _instance;

  // Se agrega 'const' al invocar String.fromEnvironment
  final String apiBaseUrl = const String.fromEnvironment('APPWRITE_ENDPOINT');
  final String projectId = const String.fromEnvironment('APPWRITE_PROJECT_ID');
  final String projectName = const String.fromEnvironment(
    'APPWRITE_PROJECT_NAME',
  );
  final String databaseId = const String.fromEnvironment('DATABASE_ID');
  final String appConfig = const String.fromEnvironment('APP_CONFIG');
  final String userSettingsTable = const String.fromEnvironment('USER_SETTINGS');

  /// Google OAuth web client: the audience of the ID tokens the app sends to
  /// Appwrite (also the provider's client ID there).
  final String googleWebClientId = const String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );

  /// Google OAuth iOS client, used by Google's sign-in sheet on iOS.
  final String googleIosClientId = const String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );

  /// Base URL of the Roadway API (vehicle catalog), e.g.
  /// `http://192.168.1.20:8080`. Empty disables the catalog.
  final String roadwayApiUrl = const String.fromEnvironment('ROADWAY_API_URL');

  /// Mapbox public token (`pk.…`). Without it maps fall back to the
  /// procedural relief.
  final String mapboxAccessToken = const String.fromEnvironment(
    'MAPBOX_ACCESS_TOKEN',
  );
  bool get isDebug => kDebugMode;
}
