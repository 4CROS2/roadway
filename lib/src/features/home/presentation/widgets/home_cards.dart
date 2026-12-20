import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/geo/mapbox_static_map.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/map/map_overlay.dart';
import 'package:roadway/src/core/ui/map/static_map_layer.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/progress_track.dart';
import 'package:roadway/src/core/ui/widgets/raised_panel.dart';
import 'package:roadway/src/core/ui/widgets/stat_tile.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_progress.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';
import 'package:roadway/src/features/vehicle/presentation/widgets/vehicle_model_view.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// The trip in progress: how far along it is and how far the tank reaches, the
/// next stop with what it means for the vehicle, and the figures it costs.
class ActiveTripCard extends StatelessWidget {
  const ActiveTripCard({
    super.key,
    required this.progress,
    this.reveal = const AlwaysStoppedAnimation<double>(1),
  });

  final TripProgress progress;
  final Animation<double> reveal;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Trip trip = progress.trip;
    final Color tint = palette.routes;
    final StopForecast? next = progress.next;

    return RaisedPanel(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      trip.title,
                      style: text.titleMedium!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Formatters.dateRange(trip.startsOn, trip.endsOn),
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  Formatters.percent(trip.progress),
                  style: text.labelMedium!.copyWith(
                    color: tint,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ProgressTrack(
            value: trip.progress,
            color: tint,
            range: progress.reachFraction,
            rangeColor: palette.charging,
            reveal: reveal,
            marks: <TrackMark>[
              for (final StopForecast forecast in progress.upcoming)
                TrackMark(
                  at: forecast.stop.at.fractionOf(trip.length),
                  color: forecast.stop.kind.color(palette),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Text(
                '${Formatters.kilometers(trip.travelled)} km recorridos',
                style: text.labelSmall!.copyWith(color: palette.inkMuted),
              ),
              const Spacer(),
              if (progress.reach case final Kilometers reach)
                Text(
                  'Tanque hasta el km ${Formatters.kilometers(reach)}',
                  style: text.labelSmall!.copyWith(
                    color: palette.charging,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          if (next != null) ...<Widget>[
            const SizedBox(height: 16),
            _NextStop(progress: progress, forecast: next),
          ],
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: StatTile(
                  glyph: AppGlyph.wallet,
                  color: palette.lodging,
                  value: Formatters.money(trip.estimatedCost),
                  label: 'Gasto estimado',
                ),
              ),
              if (trip.fuelLevel case final double level)
                Expanded(
                  child: StatTile(
                    glyph: AppGlyph.fuel,
                    color: palette.fuel,
                    value: '${(level * 100).round()}',
                    unit: '%',
                    label: 'Tanque',
                  ),
                ),
            ],
          ),
        ],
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
    final Color color = stop.kind.color(palette);
    final Kilometers? left = forecast.rangeOnArrival;
    final String distance =
        'A ${Formatters.kilometers(progress.distanceTo(stop))} km';
    final String detail = stop.kind.restoresRange && left != null
        ? '$distance · llegas con ${Formatters.kilometers(left)} km de alcance'
        : '$distance${stop.note == null ? '' : ' · ${stop.note}'}';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(14),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  offset: const Offset(0, 6),
                  blurRadius: 14,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: AppGlyphIcon(
              stop.kind.glyph,
              color: palette.surface,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Próxima parada · ${stop.kind.label}',
                  style: text.labelSmall!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  stop.name,
                  style: text.titleSmall!.copyWith(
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
      ),
    );
  }
}

/// The fixed plate of figures every plan is computed with.
class VehicleCard extends StatelessWidget {
  const VehicleCard({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final EnergySource energy = vehicle.energy;
    return RaisedPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: Color(vehicle.paintArgb),
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.outline, width: 2),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${vehicle.name} · ${vehicle.year}',
                  style: text.titleMedium!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                energy.label,
                style: text.labelMedium!.copyWith(color: palette.inkMuted),
              ),
            ],
          ),
          SizedBox(
            height: 150,
            child: VehicleModelView(
              paint: Color(vehicle.paintArgb),
              silhouette: VehicleSilhouettes.of(vehicle),
              semanticLabel: '${vehicle.name} en 3D',
              initialYaw: 0.7,
              pitch: 0.18,
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: StatTile(
                  glyph: AppGlyph.routes,
                  color: palette.routes,
                  value: Formatters.kilometers(vehicle.range),
                  unit: 'km',
                  label: 'Autonomía',
                ),
              ),
              Expanded(
                child: StatTile(
                  glyph: energy == EnergySource.electric
                      ? AppGlyph.evCharging
                      : AppGlyph.fuel,
                  color: palette.fuel,
                  value: Formatters.integer(vehicle.capacity),
                  unit: energy.capacityUnit,
                  label: energy == EnergySource.electric ? 'Batería' : 'Tanque',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          StatTile(
            glyph: AppGlyph.gauge,
            color: palette.charging,
            value: Formatters.decimal(vehicle.efficiency),
            unit: energy.efficiencyUnit,
            label: 'Consumo',
          ),
        ],
      ),
    );
  }
}

/// A past trip: its route over satellite imagery, then its name, dates and
/// distance.
class RecentTripCard extends StatelessWidget {
  const RecentTripCard({super.key, required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return RaisedPanel(
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 132,
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final MapViewport viewport = MapViewport.fit(
                  trip.route,
                  constraints.biggest,
                  padding: const EdgeInsets.all(28),
                  maxZoom: 13,
                );
                return StaticMapLayer(
                  viewport: viewport,
                  style: MapboxStyle.satellite,
                  reliefSeed: trip.route.length * 1.7,
                  overlays: <MapOverlay>[
                    MapPolyline(
                      points: trip.route,
                      color: palette.surface,
                      width: 3.5,
                      casing: palette.ink.withValues(alpha: 0.35),
                    ),
                    MapMarker(
                      point: trip.route.first,
                      color: palette.surface,
                      radius: 4,
                      ring: palette.ink.withValues(alpha: 0.35),
                    ),
                    MapMarker(
                      point: trip.route.last,
                      color: palette.places,
                      radius: 5,
                      ring: palette.surface,
                    ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        trip.title,
                        style: text.titleSmall!.copyWith(
                          color: palette.ink,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        Formatters.dateRange(trip.startsOn, trip.endsOn),
                        style: text.bodySmall!.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Text.rich(
                  TextSpan(
                    text: Formatters.kilometers(trip.length),
                    style: text.figure.copyWith(color: palette.ink),
                    children: <InlineSpan>[
                      TextSpan(
                        text: ' km',
                        style: text.unit.copyWith(color: palette.inkMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
