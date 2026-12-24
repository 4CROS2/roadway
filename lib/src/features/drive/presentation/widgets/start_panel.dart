import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/features/drive/presentation/cubit/drive_cubit.dart';
import 'package:roadway/src/features/drive/presentation/widgets/drive_panel.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/weather/presentation/widgets/weather_glyphs.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The start of a trip: when it would arrive leaving now, what it costs and
/// what waits on the way.
class StartPanel extends StatelessWidget {
  const StartPanel({
    super.key,
    required this.state,
    required this.now,
    required this.onStart,
  });

  final DriveState state;
  final DateTime now;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final RouteOption route = state.route!;
    final RouteWeather? arrival = route.weather?.lastOrNull;
    final int signs = state.cameras.length + state.reports.visible.length;
    final String? blocked = switch (state.locationUnavailable) {
      LocationUnavailable.serviceOff =>
        'Activa la ubicación del dispositivo para empezar.',
      LocationUnavailable.denied =>
        'Necesitamos tu ubicación para guiarte. Inténtalo de nuevo.',
      LocationUnavailable.deniedForever =>
        'Permite la ubicación para Roadway en los ajustes del dispositivo.',
      null => null,
    };
    return DrivePanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            state.request!.destination.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (route.summary.isNotEmpty)
            Text(
              'Por ${route.summary}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium!.copyWith(color: palette.inkMuted),
            ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: DriveFigure(
                  value: Formatters.time(
                    now.add(route.duration),
                    minutes: true,
                  ),
                  label: 'Llegada saliendo ya',
                  tone: palette.routes,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DriveFigure(
                  value: Formatters.duration(route.duration),
                  label: '${Formatters.kilometers(route.distance)} km',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DriveFigure(
                  value: Formatters.money(route.cost),
                  label: 'Gasto estimado',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Fact(
            icon: DuotoneIcon(
              RoadwayIcons.car,
              size: 20,
              color: route.traffic == TrafficLevel.heavy
                  ? Theme.of(context).colorScheme.error
                  : palette.inkMuted,
            ),
            label: route.delay.inMinutes < 1
                ? route.traffic.label
                : '${route.traffic.label}, '
                      '+${Formatters.duration(route.delay)}',
          ),
          if (route.tolls.isNotEmpty)
            _Fact(
              icon: DuotoneIcon(
                RoadwayIcons.wallet,
                size: 20,
                color: palette.inkMuted,
              ),
              label:
                  '${Intl.plural(route.tolls.length, locale: Formatters.locale, one: '1 peaje', other: '${route.tolls.length} peajes')}'
                  ' · ${Formatters.money(route.tollsTotal)}'
                  '${route.tollsUnpriced > 0 ? ' y otros sin tarifa' : ''}',
            ),
          if (arrival != null)
            _Fact(
              icon: SkyIcon(
                arrival.condition,
                day: arrival.isDay ?? true,
                size: 20,
              ),
              label: <String>[
                'Al llegar: ${arrival.description}',
                if (arrival.temperature case final double celsius)
                  Formatters.degrees(celsius),
              ].join(', '),
            ),
          if (signs > 0)
            _Fact(
              icon: DuotoneIcon(
                RoadwayIcons.warningCircle,
                size: 20,
                color: palette.fuel,
              ),
              label: Intl.plural(
                signs,
                locale: Formatters.locale,
                one: '1 cámara o novedad en la vía',
                other: '$signs cámaras y novedades en la vía',
              ),
            ),
          if (blocked != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              blocked,
              style: text.bodyMedium!.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(label: 'Iniciar viaje', onPressed: onStart),
          if (state.cameras.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            // Required by the license of the data.
            Text(
              'Cámaras: © OpenStreetMap contributors',
              textAlign: TextAlign.center,
              style: text.labelSmall!.copyWith(color: palette.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label});

  final Widget icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: <Widget>[
        ExcludeSemantics(child: icon),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.bodyMedium!.copyWith(
              color: context.palette.ink,
            ),
          ),
        ),
      ],
    ),
  );
}
