import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/trips/domain/entity/saved_trip.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// A saved trip: where, when, how long and what it costs. Tapping plans it
/// again with today's traffic and weather; the menu deletes it.
class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.trip,
    required this.now,
    required this.onOpen,
    required this.onDelete,
  });

  final SavedTrip trip;
  final DateTime now;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final bool upcoming = trip.isUpcoming(now);
    final Color tone = upcoming ? palette.routes : palette.inkMuted;
    return Pressable(
      onPressed: onOpen,
      pressedScale: 0.985,
      semanticLabel:
          'Viaje de ${trip.origin.name} a ${trip.destination.name}, '
          '${_when(now)}. Toca para ver la ruta',
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 8, 16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.outline, width: 0.5),
          boxShadow: palette.raised(0.6),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: DuotoneIcon(
                trip.kind == TripKind.roundTrip
                    ? RoadwayIcons.route
                    : RoadwayIcons.flag,
                size: 24,
                color: tone,
                secondaryColor: tone.withValues(alpha: 0.35),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      _Tag(label: _when(now), color: tone),
                      const SizedBox(width: 6),
                      _Tag(label: trip.kind.label, color: palette.inkMuted),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${trip.origin.name} → ${trip.destination.name}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _dates(),
                    style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 4,
                    children: <Widget>[
                      _Metric(
                        icon: RoadwayIcons.clock,
                        label: Formatters.duration(trip.duration),
                      ),
                      _Metric(
                        icon: RoadwayIcons.route,
                        label: '${Formatters.kilometers(trip.distance)} km',
                      ),
                      _Metric(
                        icon: RoadwayIcons.wallet,
                        label: Formatters.money(trip.cost),
                        strong: true,
                      ),
                    ],
                  ),
                  if (trip.route.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      'Por ${trip.route}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Eliminar viaje',
              onPressed: onDelete,
              icon: DuotoneIcon(
                RoadwayIcons.close,
                size: 20,
                color: palette.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "En curso", "Hoy", "Mañana", "En 5 días", or the date for past trips.
  String _when(DateTime now) {
    if (trip.isUnderWay(now)) return 'En curso';
    if (!trip.isUpcoming(now)) return Formatters.date(trip.departure);
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime local = trip.departure.toLocal();
    final int days = DateTime(
      local.year,
      local.month,
      local.day,
    ).difference(today).inDays;
    return switch (days) {
      <= 0 => 'Hoy',
      1 => 'Mañana',
      _ => Intl.plural(
        days,
        locale: Formatters.locale,
        one: 'En 1 día',
        other: 'En $days días',
      ),
    };
  }

  String _dates() {
    final String leave =
        '${Formatters.date(trip.departure)}, '
        '${Formatters.time(trip.departure, minutes: true)}';
    final DateTime? back = trip.returnAt;
    if (back == null) return leave;
    return '$leave · regreso ${Formatters.date(back)}';
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Text(
        label,
        style: context.textTheme.labelSmall!.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, this.strong = false});

  final DuotoneIconData icon;
  final String label;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        DuotoneIcon(icon, size: 16, color: palette.inkMuted),
        const SizedBox(width: 5),
        Text(
          label,
          style: context.textTheme.bodyMedium!.copyWith(
            color: palette.ink,
            fontWeight: strong ? FontWeight.w600 : FontWeight.w500,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
