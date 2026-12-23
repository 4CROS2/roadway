import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/json.dart';
import 'package:roadway/src/features/app/domain/entity/user_preference.dart';

class UserPreferenceModel extends UserPreference {
  const new({
    required super.themeMode,
    required super.notificationsEnabled,
    required super.languageCode,
  });

  // Dark by default: the white canvas tired travellers' eyes.
  factory UserPreferenceModel.empty() => UserPreferenceModel(
        themeMode: ThemeMode.dark,
        notificationsEnabled: true,
        languageCode: 'en',
      );

  factory UserPreferenceModel.fromJson({required Json json}) {
    return UserPreferenceModel(
      themeMode: ThemeMode.dark,
      notificationsEnabled: json['notificationsEnabled'] as bool,
      languageCode: json['languageCode'] as String,
    );
  }
}
