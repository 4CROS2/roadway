import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/constants/constants.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/app/domain/entity/remote_colors.dart';

class LightTheme {
  static ThemeData fromRemoteColors(RemoteColors remoteColors) {
    const RoadwayPalette palette = RoadwayPalette.light;
    return ThemeData(
      brightness: .light,
      fontFamily: AppConstants.primaryFont,
      scaffoldBackgroundColor: remoteColors.scaffoldBackgroundColor,
      canvasColor: palette.background,
      colorScheme: ColorScheme.light(
        primary: remoteColors.primaryColor,
        surface: palette.surface,
        onSurface: palette.ink,
        onSurfaceVariant: palette.inkMuted,
        outlineVariant: palette.outline,
      ),
      extensions: <ThemeExtension<dynamic>>[palette, remoteColors.map],
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: .circular(14)),
      ),
    );
  }
}
