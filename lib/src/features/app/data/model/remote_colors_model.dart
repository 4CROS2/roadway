import 'dart:ui';

import 'package:roadway/src/core/entities/json.dart';
import 'package:roadway/src/core/extensions/color_extension.dart';
import 'package:roadway/src/core/theme/map_colors.dart';
import 'package:roadway/src/features/app/domain/entity/remote_colors.dart';

abstract class RemoteColorsModel extends RemoteColors {
  const new({
    required super.primaryColor,
    required super.primaryLightColor,
    required super.scaffoldBackgroundColor,
    required super.primaryTextColor,
    required super.secondaryTextColor,
    required super.map,
  });

  const RemoteColorsModel.empty() : super.empty();

  static Color parseColor(String value) {
    return value.toColor();
  }

  /// The map's colors under [prefix]. One that is missing or malformed keeps
  /// its [fallback], so it never costs the rest of the configuration.
  static MapColors parseMap(
    Json json, {
    required String prefix,
    required MapColors fallback,
  }) {
    Color? color(String name) {
      final Object? value = json['${prefix}_map_${name}_color'];
      if (value is! String) return null;
      try {
        return parseColor(value.trim());
      } on FormatException {
        return null;
      }
    }

    return fallback.copyWith(
      route: color('route'),
      moderateTraffic: color('traffic_moderate'),
      heavyTraffic: color('traffic_heavy'),
      severeTraffic: color('traffic_severe'),
      sky: color('sky'),
      skyHigh: color('sky_high'),
      space: color('space'),
    );
  }
}

class LightRemoteColorsModel extends RemoteColorsModel
    implements LightRemoteColors {
  const new({
    required super.primaryColor,
    required super.primaryLightColor,
    required super.scaffoldBackgroundColor,
    required super.primaryTextColor,
    required super.secondaryTextColor,
    required super.map,
  });

  factory LightRemoteColorsModel.fromJson({required Json json}) {
    return LightRemoteColorsModel(
      primaryColor: RemoteColorsModel.parseColor(
        json['light_primary_color'] as String,
      ),
      primaryLightColor: RemoteColorsModel.parseColor(
        json['light_primary_light_color'] as String,
      ),
      scaffoldBackgroundColor: RemoteColorsModel.parseColor(
        json['light_scaffold_bg'] as String,
      ),
      primaryTextColor: RemoteColorsModel.parseColor(
        json['light_primary_text_color'] as String,
      ),
      secondaryTextColor: RemoteColorsModel.parseColor(
        json['light_secondary_text_color'] as String,
      ),
      map: RemoteColorsModel.parseMap(
        json,
        prefix: 'light',
        fallback: MapColors.light,
      ),
    );
  }
}


class DarkRemoteColorsModel extends RemoteColorsModel
    implements DarkRemoteColors {
  const new({
    required super.primaryColor,
    required super.primaryLightColor,
    required super.scaffoldBackgroundColor,
    required super.primaryTextColor,
    required super.secondaryTextColor,
    required super.map,
  });

  factory DarkRemoteColorsModel.fromJson({required Json json}) {
    return DarkRemoteColorsModel(
      primaryColor: RemoteColorsModel.parseColor(
        json['dark_primary_color'] as String,
      ),
      primaryLightColor: RemoteColorsModel.parseColor(
        json['dark_primary_light_color'] as String,
      ),
      scaffoldBackgroundColor: RemoteColorsModel.parseColor(
        json['dark_scaffold_bg'] as String,
      ),
      primaryTextColor: RemoteColorsModel.parseColor(
        json['dark_primary_text_color'] as String,
      ),
      secondaryTextColor: RemoteColorsModel.parseColor(
        json['dark_secondary_text_color'] as String,
      ),
      map: RemoteColorsModel.parseMap(
        json,
        prefix: 'dark',
        fallback: MapColors.dark,
      ),
    );
  }
}