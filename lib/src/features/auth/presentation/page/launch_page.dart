import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';

/// Shown for the moment the stored session is checked.
class LaunchPage extends StatelessWidget {
  const LaunchPage({super.key});

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return ColoredBox(
      color: palette.background,
      child: Center(
        child: Semantics(
          label: 'Roadway, cargando',
          child: Text(
            'ROADWAY',
            style: context.textTheme.wordmark.copyWith(color: palette.ink),
          ),
        ),
      ),
    );
  }
}
