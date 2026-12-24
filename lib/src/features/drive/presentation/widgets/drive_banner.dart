import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/drive/domain/entity/drive_progress.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/presentation/widgets/drive_panel.dart';
import 'package:roadway/src/features/drive/presentation/widgets/road_sign_image.dart';

/// What comes next on the road, with its sign and how far it is.
class AlertBanner extends StatelessWidget {
  const AlertBanner(this.alert, {super.key});

  final DriveAlert alert;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: DrivePanel(
        padding: const EdgeInsets.fromLTRB(12, 10, 18, 10),
        radius: 20,
        child: Row(
          children: <Widget>[
            RoadSignImage(alert.kind, size: 60, speedLimit: alert.speedLimit),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _ahead(alert.distance),
                    style: text.figureLarge.copyWith(color: palette.ink),
                  ),
                  Text(
                    alert.speedLimit == null
                        ? alert.kind.label
                        : '${alert.kind.label} · ${alert.speedLimit} km/h',
                    style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "A 350 m", in steps of 50 so it does not flicker.
  static String _ahead(Kilometers distance) {
    final int meters = (distance.value * 1000 / 50).round() * 50;
    if (meters < 50) return 'Aquí';
    if (meters < 1000) return 'A ${Formatters.integer(meters)} m';
    return 'A ${Formatters.decimal(distance.value)} km';
  }
}

/// Asks whether something others reported is really there.
class VerifyBanner extends StatelessWidget {
  const VerifyBanner({super.key, required this.report, required this.onAnswer});

  final RoadReport report;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    Widget answer(String label, Color color, bool present) => Expanded(
      child: Pressable(
        onPressed: () => onAnswer(present),
        semanticLabel: label,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            style: text.titleSmall!.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
    return DrivePanel(
      padding: const EdgeInsets.all(14),
      radius: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              RoadSignImage(report.kind, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${report.kind.label}: ¿lo viste?',
                  style: text.titleMedium!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              answer('No estaba', palette.inkMuted, false),
              const SizedBox(width: 10),
              answer('Sí, ahí está', palette.charging, true),
            ],
          ),
        ],
      ),
    );
  }
}
