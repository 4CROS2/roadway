import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/constants/constants.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/app/domain/entity/remote_colors.dart';

class DarkTheme {
  static ThemeData fromRemoteColors(RemoteColors remoteColors) {
    const RoadwayPalette palette = RoadwayPalette.dark;
    return ThemeData(
      brightness: .dark,
      fontFamily: AppConstants.primaryFont,
      scaffoldBackgroundColor: remoteColors.scaffoldBackgroundColor,
      canvasColor: palette.background,
      colorScheme: ColorScheme.dark(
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
