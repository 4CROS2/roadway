import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:roadway/src/features/app/domain/entity/app_configuration.dart';

abstract interface class AppRepository {
  Stream<AppConfiguration> watchAppConfiguration();

  /// The theme the traveller chose on this device, if any.
  ThemeMode? storedThemeMode();

  Future<void> saveThemeMode(ThemeMode mode);
}