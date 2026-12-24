import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/drive/domain/entity/drive_progress.dart';
import 'package:roadway/src/features/drive/presentation/cubit/drive_cubit.dart';
import 'package:roadway/src/features/drive/presentation/widgets/drive_panel.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';
import 'package:roadway/src/features/weather/presentation/cubit/weather_cubit.dart';
import 'package:roadway/src/features/weather/presentation/widgets/weather_glyphs.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// What a driver glances at: when they arrive, what is left, how fast they
/// go, the next toll and the weather outside.
class DrivingPanel extends StatelessWidget {
  const DrivingPanel({super.key, required this.state, required this.onStop});

  final DriveState state;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final WeatherState weather = context.watch<WeatherCubit>().state;
    final DriveProgress? progress = state.progress;
    final int speed = ((state.pose?.speed ?? 0) * 3.6).round();
    final TollCharge? toll = progress?.nextToll;
    final TextStyle detail = text.bodyMedium!.copyWith(color: palette.ink);
    return DrivePanel(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                flex: 4,
                child: DriveFigure(
                  value: progress == null
                      ? '–'
                      : Formatters.time(progress.arrival, minutes: true),
                  label: state.rerouting ? 'Buscando otra ruta…' : 'Llegada',
                  tone: palette.routes,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: DriveFigure(
                  value: progress == null
                      ? '–'
                      : Formatters.duration(progress.timeLeft),
                  label: state.locationUnavailable != null
                      ? 'Sin ubicación'
                      : progress == null
                      ? 'Esperando el GPS'
                      : '${_distance(progress)} restantes',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: DriveFigure(
                  value: Formatters.integer(speed),
                  label: 'km/h',
                ),
              ),
              Pressable(
                onPressed: onStop,
                pressedScale: 0.88,
                semanticLabel: 'Terminar viaje',
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.error
                        .withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: DuotoneIcon(
                    RoadwayIcons.close,
                    size: 22,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              if (toll != null)
                Expanded(
                  child: Row(
                    children: <Widget>[
                      DuotoneIcon(
                        RoadwayIcons.wallet,
                        size: 20,
                        color: palette.inkMuted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          <String>[
                            'Peaje ${toll.name}',
                            if (toll.price case final price?)
                              Formatters.money(price),
                            if (progress!.nextTollDistance case final left?)
                              'a ${Formatters.kilometers(left)} km',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: detail,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Expanded(
                  child: Text('Sin más peajes en la ruta', style: detail),
                ),
              const SizedBox(width: 12),
              if (weather.weather case final WeatherNow now) ...<Widget>[
                SkyIcon(
                  now.condition,
                  day: now.isDay ?? true,
                  size: 24,
                  semanticLabel: now.description,
                ),
                const SizedBox(width: 6),
                Text(weather.temperature ?? '', style: detail),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static String _distance(DriveProgress progress) => progress.left.value < 10
      ? '${Formatters.decimal(progress.left.value)} km'
      : '${Formatters.kilometers(progress.left)} km';
}

/// The end of the trip.
class ArrivedPanel extends StatelessWidget {
  const ArrivedPanel({
    super.key,
    required this.destination,
    required this.onDone,
  });

  final String destination;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => DrivePanel(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Llegaste a $destination',
          style: context.textTheme.titleLarge!.copyWith(
            color: context.palette.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(label: 'Terminar', onPressed: onDone),
      ],
    ),
  );
}
