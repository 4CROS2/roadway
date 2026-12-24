import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/drive/presentation/widgets/road_sign_image.dart';

/// Picks what to report: big targets, one tap.
class ReportSheet extends StatelessWidget {
  const ReportSheet({super.key});

  static Future<RoadSignKind?> show(BuildContext context) =>
      showModalBottomSheet<RoadSignKind>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: context.palette.surface,
        builder: (_) => const ReportSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '¿Qué hay en la vía?',
              style: text.titleLarge!.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Los demás lo verán cuando otros viajeros lo confirmen.',
              style: text.bodyMedium!.copyWith(color: palette.inkMuted),
            ),
            const SizedBox(height: 16),
            GridView.extent(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              maxCrossAxisExtent: 130,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.86,
              children: <Widget>[
                for (final RoadSignKind kind in RoadSignKind.reportable)
                  Pressable(
                    onPressed: () => Navigator.of(context).pop(kind),
                    semanticLabel: kind.label,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: palette.background,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Expanded(
                            child: FittedBox(child: RoadSignImage(kind)),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            kind.label,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelMedium!.copyWith(
                              color: palette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
