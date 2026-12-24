import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/json.dart';
import 'package:roadway/src/core/theme/theme.dart';
import 'package:roadway/src/features/app/data/model/app_configuration_model.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';

/// The rows every version of the app has needed.
final Json _base = <String, dynamic>{
  for (final String mode in <String>['light', 'dark'])
    for (final String name in <String>[
      'primary_color',
      'primary_light_color',
      'scaffold_bg',
      'primary_text_color',
      'secondary_text_color',
    ])
      '${mode}_$name': '0xFF112233',
};

AppState _state(Json rows) => AppState(
  appConfiguration: AppConfigurationModel.fromJson(
    json: <String, dynamic>{..._base, ...rows},
  ),
);

void main() {
  test('every map color comes from its row, by mode', () {
    const List<String> names = <String>[
      'route',
      'traffic_moderate',
      'traffic_heavy',
      'traffic_severe',
      'sky',
      'sky_high',
      'space',
    ];
    final AppState state = _state(<String, dynamic>{
      for (final (int i, String name) in names.indexed) ...<String, dynamic>{
        'light_map_${name}_color': '0xFF00000$i',
        'dark_map_${name}_color': '0xFF00001$i',
      },
    });

    expect(state.lightTheme.extension<MapColors>()!.props, <Color>[
      for (int i = 0; i < names.length; i++) Color(0xFF000000 + i),
    ]);
    expect(state.darkTheme.extension<MapColors>()!.props, <Color>[
      for (int i = 0; i < names.length; i++) Color(0xFF000010 + i),
    ]);
  });

  test('a missing or malformed color keeps its own fallback only', () {
    final AppState state = _state(<String, dynamic>{
      'light_map_traffic_heavy_color': 'rojo',
      'light_map_traffic_severe_color': '0xFF010203',
    });

    expect(
      state.lightTheme.extension<MapColors>(),
      MapColors.light.copyWith(severeTraffic: const Color(0xFF010203)),
    );
    expect(state.darkTheme.extension<MapColors>(), MapColors.dark);
    expect(state.lightTheme.colorScheme.primary, const Color(0xFF112233));
  });

  test('changing only a map color rebuilds the theme', () {
    final AppState state = _state(const <String, dynamic>{});
    final AppState next = state.copyWith(
      appConfiguration: _state(<String, dynamic>{
        'light_map_traffic_heavy_color': '0xFFFF0000',
      }).appConfiguration,
    );

    expect(
      next.lightTheme.extension<MapColors>()!.heavyTraffic,
      const Color(0xFFFF0000),
    );
  });
}
