import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/profile/presentation/widgets/language_picker.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Español or English.
class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key});

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return ProfileSubpage(
      title: 'Idioma',
      children: <Widget>[
        const SizedBox(height: 16),
        const LanguagePicker(),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DuotoneIcon(
              RoadwayIcons.info,
              size: 18,
              color: palette.inkMuted,
              secondaryColor: palette.routes.withValues(alpha: 0.3),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Por ahora los textos de Roadway están en español; el idioma '
                'cambia fechas, menús y controles del sistema.',
                style: context.textTheme.bodySmall!.copyWith(
                  color: palette.inkMuted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
