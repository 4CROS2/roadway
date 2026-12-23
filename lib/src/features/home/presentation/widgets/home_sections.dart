import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/network_photo.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/core/ui/widgets/progress_track.dart';
import 'package:roadway/src/features/destination/domain/entity/destination.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_estimate.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_progress.dart';
import 'package:roadway/src/features/trip/presentation/widgets/trip_map.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_models.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';
import 'package:roadway/src/features/vehicle/presentation/widgets/vehicle_model_view.dart';

/// A section title with an optional trailing action, Airbnb-style: no
/// eyebrow, no icon, the title carries itself.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
            ),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle!,
                style: text.bodyMedium!.copyWith(color: palette.inkMuted),
              ),
            ),
        ],
      ),
    );
  }
}

/// The trip in progress: the live 3D map with the traveller's car on the
/// road, then where the trip stands and what comes next.
class ActiveTripCard extends StatelessWidget {
  const ActiveTripCard({
    super.key,
    required this.progress,
    required this.vehicle,
    required this.reveal,
    required this.flyIn,
    required this.onPressed,
    this.spot,
  });

  final TripProgress progress;
  final Vehicle vehicle;

  /// The vehicle's live spot, when the device shares its location.
  final VehicleSpot? spot;
  final Animation<double> reveal;
  final bool flyIn;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Trip trip = progress.trip;
    final StopForecast? next = progress.next;

    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.985,
      semanticLabel: 'Viaje en curso a ${trip.destination}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 268,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    TripMap(
                      progress: progress,
                      vehicle: vehicle,
                      spot: spot,
                      reveal: reveal,
                      flyIn: flyIn,
                    ),
                    Positioned(
                      left: 14,
                      top: 14,
                      child: _Badge(
                        label:
                            'En curso · ${Formatters.percent(trip.progress)}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${trip.origin} → ${trip.destination}',
                    style: text.titleMedium!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  Formatters.dateRange(trip.startsOn, trip.endsOn),
                  style: text.bodySmall!.copyWith(color: palette.inkMuted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${Formatters.kilometers(trip.travelled)} de '
              '${Formatters.kilometers(trip.length)} km · '
              '${Formatters.money(trip.estimatedCost)} estimado',
              style: text.bodyMedium!.copyWith(
                color: palette.inkMuted,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 14),
            ProgressTrack(
              value: trip.progress,
              color: palette.ink,
              range: progress.reachFraction,
              rangeColor: palette.charging.withValues(alpha: 0.22),
              reveal: reveal,
              height: 6,
              marks: <TrackMark>[
                for (final TripStop stop in trip.stops)
                  TrackMark(
                    at: stop.at.fractionOf(trip.length),
                    color: stop.kind.color(palette),
                  ),
              ],
            ),
            if (next != null) ...<Widget>[
              const SizedBox(height: 16),
              _NextStop(progress: progress, forecast: next),
            ],
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(999),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.12),
            offset: const Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          label,
          style: context.textTheme.labelMedium!.copyWith(
            color: palette.ink,
            fontWeight: FontWeight.w600,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _NextStop extends StatelessWidget {
  const _NextStop({required this.progress, required this.forecast});

  final TripProgress progress;
  final StopForecast forecast;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final TripStop stop = forecast.stop;
    final Kilometers? left = forecast.rangeOnArrival;
    final Color tint = stop.kind.color(palette);
    final String detail = stop.kind.restoresRange && left != null
        ? 'Llegas con ${Formatters.kilometers(left)} km de alcance'
        : stop.note ?? stop.kind.label;

    return Row(
      children: <Widget>[
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: AppGlyphIcon(stop.kind.glyph, size: 22, color: tint),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${stop.kind.label} en ${stop.name} · a '
                '${Formatters.kilometers(progress.distanceTo(stop))} km',
                style: text.bodyMedium!.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                detail,
                style: text.bodySmall!.copyWith(color: palette.inkMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A destination photo card: the photo leads, three short lines follow, and
/// the price is the one bold figure, computed for the traveller's car.
class DestinationCard extends StatelessWidget {
  const DestinationCard({
    super.key,
    required this.destination,
    required this.estimate,
    required this.energy,
    required this.width,
    required this.onPressed,
  });

  final Destination destination;
  final TripEstimate? estimate;
  final EnergySource energy;
  final double width;
  final VoidCallback onPressed;

  static String heroTag(Destination destination) =>
      'destination-photo-${destination.id}';

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return SizedBox(
      width: width,
      child: Pressable(
        onPressed: onPressed,
        semanticLabel: '${destination.name}, ${destination.region}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            NetworkPhoto(
              photo: destination.photo,
              aspectRatio: 1,
              borderRadius: BorderRadius.circular(18),
              heroTag: heroTag(destination),
            ),
            const SizedBox(height: 12),
            Text(
              '${destination.name}, ${destination.region}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleSmall!.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${Formatters.kilometers(destination.distance)} km · '
              '${Formatters.duration(destination.drive)}',
              style: text.bodySmall!.copyWith(color: palette.inkMuted),
            ),
            if (estimate != null) ...<Widget>[
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(
                      text: Formatters.money(estimate!.cost),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(text: ' en ${energy.label.toLowerCase()}'),
                  ],
                ),
                style: text.bodySmall!.copyWith(
                  color: palette.ink,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A past trip as a list row: square photo, title, dates and distance.
class TripRow extends StatelessWidget {
  const TripRow({super.key, required this.trip, required this.onPressed});

  final Trip trip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.98,
      semanticLabel: trip.title,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 64,
              height: 64,
              child: trip.cover == null
                  ? DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.outline,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    )
                  : NetworkPhoto(
                      photo: trip.cover!,
                      aspectRatio: 1,
                      borderRadius: BorderRadius.circular(12),
                    ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    trip.destination,
                    style: text.titleSmall!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Desde ${trip.origin} · '
                    '${Formatters.dateRange(trip.startsOn, trip.endsOn)}',
                    style: text.bodySmall!.copyWith(color: palette.inkMuted),
                  ),
                  Text(
                    '${Formatters.kilometers(trip.length)} km · '
                    '${Formatters.money(trip.estimatedCost)}',
                    style: text.bodySmall!.copyWith(color: palette.inkMuted),
                  ),
                ],
              ),
            ),
            AppGlyphIcon(AppGlyph.chevron, size: 20, color: palette.inkMuted),
          ],
        ),
      ),
    );
  }
}

/// The traveller's vehicle: the 3D car in its paint, turnable, over its
/// figures separated by hairlines.
class VehicleSummary extends StatelessWidget {
  const VehicleSummary({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final bool electric = vehicle.energy == EnergySource.electric;
    final VehicleModelAsset? model = VehicleModels.of(vehicle);

    Widget figure(String value, String label) => Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: text.titleMedium!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: text.bodySmall!.copyWith(color: palette.inkMuted)),
        ],
      ),
    );
    Widget divider() =>
        SizedBox(height: 32, child: VerticalDivider(color: palette.outline));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.outline),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                vehicle.name,
                style: text.titleMedium!.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${vehicle.year} · ${vehicle.energy.label}',
                style: text.bodySmall!.copyWith(color: palette.inkMuted),
              ),
              SizedBox(
                height: 170,
                child: VehicleModelView(
                  paint: Color(vehicle.paintArgb),
                  silhouette: VehicleSilhouettes.of(vehicle),
                  mesh: model == null ? null : VehicleModels.preview(model),
                  semanticLabel: '${vehicle.name} en 3D, desliza para girarlo',
                  initialYaw: 0.7,
                  pitch: 0.16,
                ),
              ),
              Row(
                children: <Widget>[
                  figure(
                    '${Formatters.kilometers(vehicle.range)} km',
                    'Autonomía',
                  ),
                  divider(),
                  figure(
                    '${Formatters.integer(vehicle.capacity)} '
                    '${vehicle.energy.capacityUnit}',
                    electric ? 'Batería' : 'Tanque',
                  ),
                  divider(),
                  figure(
                    Formatters.decimal(vehicle.efficiency),
                    vehicle.energy.efficiencyUnit,
                  ),
                ],
              ),
              if (model != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    model.credit,
                    style: text.labelSmall!.copyWith(color: palette.inkMuted),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
