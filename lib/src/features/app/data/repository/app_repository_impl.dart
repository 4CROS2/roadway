import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:roadway/src/core/entities/json.dart';
import 'package:roadway/src/features/app/data/datasource/app_datasource.dart';
import 'package:roadway/src/features/app/data/datasource/preference_store.dart';
import 'package:roadway/src/features/app/data/model/app_configuration_model.dart';
import 'package:roadway/src/features/app/domain/entity/app_configuration.dart';
import 'package:roadway/src/features/app/domain/repository/app_repository.dart';

class AppRepositoryImpl implements AppRepository {
  const new({required this._datasource, required this._preferences});

  final AppDatasource _datasource;
  final PreferenceStore _preferences;

  @override
  Stream<AppConfiguration> watchAppConfiguration() async* {
    final Stream<Json> stream = _datasource.watchAppConfiguration();
    try {
      yield* stream.map((json) => AppConfigurationModel.fromJson(json: json));
    } catch (e) {
      throw Exception('Failed to watch app configuration: $e');
    }
  }

  @override
  ThemeMode? storedThemeMode() => _preferences.themeMode();

  @override
  Future<void> saveThemeMode(ThemeMode mode) =>
      _preferences.saveThemeMode(mode);
}
