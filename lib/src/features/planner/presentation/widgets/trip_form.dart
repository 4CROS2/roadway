import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// A raised card, the planner's building block.
class PlannerCard extends StatelessWidget {
  const PlannerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.outline.withValues(alpha: 0.6)),
        boxShadow: palette.raised(0.6),
      ),
      child: child,
    );
  }
}

/// A two-tone icon on a square tinted with its category color.
class TintedIcon extends StatelessWidget {
  const TintedIcon(this.icon, {super.key, required this.tint, this.size = 40});

  final DuotoneIconData icon;
  final Color tint;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: DuotoneIcon(
        icon,
        size: size * 0.52,
        color: tint,
        secondaryColor: tint.withValues(alpha: 0.35),
      ),
    );
  }
}

/// Where from and where to, with a button to trade them.
class PlacesCard extends StatelessWidget {
  const PlacesCard({
    super.key,
    required this.origin,
    required this.destination,
    required this.onOrigin,
    required this.onDestination,
    required this.onSwap,
    this.originError,
    this.destinationError,
  });

  final PlannerPlace? origin;
  final PlannerPlace? destination;
  final VoidCallback onOrigin;
  final VoidCallback onDestination;
  final VoidCallback? onSwap;
  final String? originError;
  final String? destinationError;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return PlannerCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Stack(
        children: <Widget>[
          Column(
            children: <Widget>[
              _PlaceField(
                label: 'Desde',
                icon: origin?.isCurrent ?? true
                    ? RoadwayIcons.crosshair
                    : RoadwayIcons.navigationArrow,
                tint: palette.routes,
                place: origin,
                placeholder: '¿Desde dónde sales?',
                error: originError,
                onPressed: onOrigin,
              ),
              Padding(
                padding: const EdgeInsets.only(left: 72, right: 64),
                child: Divider(height: 1, color: palette.outline),
              ),
              _PlaceField(
                label: 'Hacia',
                icon: RoadwayIcons.flag,
                tint: palette.places,
                place: destination,
                placeholder: '¿A dónde vas?',
                error: destinationError,
                onPressed: onDestination,
              ),
            ],
          ),
          Positioned(
            right: 14,
            top: 0,
            bottom: 0,
            child: Center(
              child: Material(
                color: palette.surface,
                shape: CircleBorder(side: BorderSide(color: palette.outline)),
                child: IconButton(
                  tooltip: 'Intercambiar origen y destino',
                  onPressed: onSwap,
                  icon: Icon(
                    Icons.swap_vert_rounded,
                    color: onSwap == null ? palette.outline : palette.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaceField extends StatelessWidget {
  const _PlaceField({
    required this.label,
    required this.icon,
    required this.tint,
    required this.place,
    required this.placeholder,
    required this.onPressed,
    this.error,
  });

  final String label;
  final DuotoneIconData icon;
  final Color tint;
  final PlannerPlace? place;
  final String placeholder;
  final String? error;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final PlannerPlace? place = this.place;
    final Color errorColor = Theme.of(context).colorScheme.error;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.985,
      semanticLabel: '$label: ${place?.name ?? placeholder}',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 72, 12),
        child: Row(
          children: <Widget>[
            TintedIcon(icon, tint: tint),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: text.labelMedium!.copyWith(color: palette.inkMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    place?.name ?? placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium!.copyWith(
                      color: place == null ? palette.inkMuted : palette.ink,
                      fontWeight: place == null
                          ? FontWeight.w400
                          : FontWeight.w600,
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: text.bodySmall!.copyWith(color: errorColor),
                    )
                  else if (place != null && place.area.isNotEmpty)
                    Text(
                      place.area,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One way or round trip, as two pills.
class TripKindToggle extends StatelessWidget {
  const TripKindToggle({super.key, required this.kind, required this.onKind});

  final TripKind kind;
  final ValueChanged<TripKind> onKind;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.outline.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: <Widget>[
          for (final TripKind option in TripKind.values)
            Expanded(
              child: Semantics(
                selected: option == kind,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onKind(option),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: option == kind
                          ? palette.surface
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: option == kind
                          ? palette.raised(0.35)
                          : const <BoxShadow>[],
                    ),
                    child: Text(
                      option.label,
                      style: context.textTheme.labelLarge!.copyWith(
                        color: option == kind ? palette.ink : palette.inkMuted,
                        fontWeight: option == kind
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A row that opens a picker: icon, label, value and an optional error.
class PickerRow extends StatelessWidget {
  const PickerRow({
    super.key,
    required this.icon,
    required this.tint,
    required this.label,
    required this.value,
    required this.onPressed,
    this.error,
    this.trailing,
  });

  final DuotoneIconData icon;
  final Color tint;
  final String label;
  final String value;
  final VoidCallback? onPressed;
  final String? error;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.985,
      semanticLabel: '$label: $value',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            TintedIcon(icon, tint: tint),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: text.labelMedium!.copyWith(color: palette.inkMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: text.bodyLarge!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: text.bodySmall!.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// The vehicle the trip is costed for.
class VehicleRow extends StatelessWidget {
  const VehicleRow({super.key, required this.vehicle, this.error});

  final Vehicle? vehicle;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final Vehicle? vehicle = this.vehicle;
    final bool electric = vehicle?.energy == EnergySource.electric;
    final String unit = electric ? 'kWh' : 'L';
    return PickerRow(
      icon: RoadwayIcons.car,
      tint: electric ? palette.charging : palette.fuel,
      label: 'Vehículo',
      value: vehicle == null
          ? 'Sin vehículo'
          : '${vehicle.name} · '
                '${Formatters.decimal(vehicle.efficiency)} km/$unit',
      error: error,
      onPressed: null,
    );
  }
}
