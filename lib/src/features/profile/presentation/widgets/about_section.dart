import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Who the app's data and art come from, under which license.
final class DataCredit {
  const DataCredit({
    required this.source,
    required this.use,
    required this.icon,
    required this.tone,
  });

  final String source;
  final String use;
  final DuotoneIconData icon;
  final Color Function(RoadwayPalette palette) tone;
}

/// The app's version and the credits its data and art require.
class AboutSection extends StatelessWidget {
  const AboutSection({super.key, required this.version});

  /// Null while it is read.
  final String? version;

  static final List<DataCredit> credits = <DataCredit>[
    DataCredit(
      source: 'Mapbox',
      use: 'Mapas, rutas y tráfico',
      icon: RoadwayIcons.map,
      tone: (RoadwayPalette p) => p.routes,
    ),
    DataCredit(
      source: 'Open-Meteo',
      use: 'Pronóstico del clima',
      icon: RoadwayIcons.cloudSun,
      tone: (RoadwayPalette p) => p.places,
    ),
    DataCredit(
      source: 'INVÍAS y ANI · datos.gov.co',
      use: 'Peajes. Datos de INVÍAS bajo licencia CC BY-SA 4.0',
      icon: RoadwayIcons.wallet,
      tone: (RoadwayPalette p) => p.fuel,
    ),
    DataCredit(
      source: 'Unsplash',
      use: 'Fotos de destinos',
      icon: RoadwayIcons.images,
      tone: (RoadwayPalette p) => p.lodging,
    ),
    DataCredit(
      source: 'Hugeicons',
      use: 'Iconos, licencia MIT',
      icon: RoadwayIcons.star,
      tone: (RoadwayPalette p) => p.charging,
    ),
    DataCredit(
      source: '«2022 Nissan Qashqai» de tonielpro520',
      use: 'Modelo 3D, licencia CC BY 4.0',
      icon: RoadwayIcons.carProfile,
      tone: (RoadwayPalette p) => p.routes,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return ProfileCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconBadge(RoadwayIcons.navigationArrow, tone: palette.routes),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Roadway',
                      style: text.wordmark.copyWith(color: palette.ink),
                    ),
                    Text(
                      version == null ? 'Versión' : 'Versión $version',
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Datos y créditos',
            style: text.labelLarge!.copyWith(
              color: palette.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          for (final DataCredit credit in credits) ...<Widget>[
            if (credit != credits.first) const ProfileDivider(),
            ProfileRow(
              icon: credit.icon,
              tone: credit.tone(palette),
              title: credit.source,
              detail: credit.use,
            ),
          ],
        ],
      ),
    );
  }
}
