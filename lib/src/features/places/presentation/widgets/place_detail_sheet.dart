import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/domain/entity/place_links.dart';
import 'package:roadway/src/features/places/presentation/widgets/place_category_style.dart';
import 'package:roadway_icons/roadway_icons.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shows [place] in a bottom sheet: where it is, how to reach it, and its
/// phone, website and hours when known.
Future<void> showPlaceDetail(
  BuildContext context, {
  required Place place,
  required String attribution,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    builder: (_) => PlaceDetailSheet(place: place, attribution: attribution),
  );
}

class PlaceDetailSheet extends StatelessWidget {
  const PlaceDetailSheet({
    super.key,
    required this.place,
    required this.attribution,
  });

  final Place place;
  final String attribution;

  Future<void> _open(BuildContext context, Uri uri, String what) async {
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    bool opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      opened = false;
    }
    if (!opened) {
      messenger?.showSnackBar(
        SnackBar(content: Text('No pudimos abrir $what')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Color tone = place.category.color(palette);
    final TargetPlatform platform = Theme.of(context).platform;
    final bool apple =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final Uri? call = PlaceLinks.call(place);
    final Uri? website = PlaceLinks.website(place);
    final String? hours = place.openHours?.summary(DateTime.now());
    final String address = <String>[
      if (place.address.isNotEmpty) place.address,
      if (place.locality.isNotEmpty) place.locality,
    ].join('\n');

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                PlaceCategoryTile(category: place.category, size: 52),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        <String>[
                          place.category.singular,
                          if (place.distance case final double meters)
                            'a ${distanceLabel(meters)}',
                        ].join(' · ').toUpperCase(),
                        style: text.labelSmall!.copyWith(
                          color: tone,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        place.name,
                        style: text.titleLarge!.copyWith(
                          color: palette.ink,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (address.isNotEmpty)
              _InfoRow(
                icon: DuotoneIcon(
                  RoadwayIcons.mapPin,
                  size: 22,
                  color: tone,
                  secondaryColor: tone.withValues(alpha: 0.35),
                ),
                title: address,
              ),
            if (hours != null)
              _InfoRow(
                icon: DuotoneIcon(
                  RoadwayIcons.clock,
                  size: 22,
                  color: tone,
                  secondaryColor: tone.withValues(alpha: 0.35),
                ),
                title: hours,
              ),
            if (place.brand case final String brand)
              _InfoRow(
                icon: DuotoneIcon(
                  RoadwayIcons.star,
                  size: 22,
                  color: tone,
                  secondaryColor: tone.withValues(alpha: 0.35),
                ),
                title: brand,
              ),
            const SizedBox(height: 20),
            _PrimaryAction(
              label: 'Cómo llegar',
              color: tone,
              onPressed: () => _open(
                context,
                PlaceLinks.directions(place, apple: apple),
                'la app de mapas',
              ),
            ),
            if (call != null || website != null) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  if (call != null)
                    Expanded(
                      child: _SecondaryAction(
                        icon: Icons.call_outlined,
                        label: 'Llamar',
                        onPressed: () => _open(context, call, 'el teléfono'),
                      ),
                    ),
                  if (call != null && website != null)
                    const SizedBox(width: 10),
                  if (website != null)
                    Expanded(
                      child: _SecondaryAction(
                        icon: Icons.language,
                        label: 'Sitio web',
                        onPressed: () =>
                            _open(context, website, 'el sitio web'),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Text(
              attribution,
              style: text.bodySmall!.copyWith(color: palette.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title});

  final Widget icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          icon,
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: context.textTheme.bodyMedium!.copyWith(
                color: palette.ink,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: label,
      child: Container(
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DuotoneIcon(
              RoadwayIcons.navigationArrow,
              size: 20,
              color: Colors.white,
              secondaryColor: Colors.white.withValues(alpha: 0.45),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: context.textTheme.titleSmall!.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SecondaryAction extends StatelessWidget {
  const _SecondaryAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Pressable(
      onPressed: onPressed,
      semanticLabel: label,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 19, color: palette.ink),
            const SizedBox(width: 8),
            Text(
              label,
              style: context.textTheme.labelLarge!.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
