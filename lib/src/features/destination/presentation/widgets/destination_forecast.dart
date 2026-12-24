import 'package:roadway/src/core/state/status.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/numeric_text.dart';
import 'package:roadway/src/features/destination/presentation/cubit/destination_weather_cubit.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_report.dart';
import 'package:roadway/src/features/weather/presentation/widgets/weather_glyphs.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The weather at the destination: now, hour by hour, and what it will be
/// like on arrival if the traveller leaves now.
class DestinationForecast extends StatelessWidget {
  const DestinationForecast({super.key, required this.place});

  /// The destination's name, for the title.
  final String place;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final DestinationWeatherState state = context
        .watch<DestinationWeatherCubit>()
        .state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'El clima en $place',
            style: text.titleMedium!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
            alignment: Alignment.topLeft,
            children: <Widget>[...previous, ?current],
          ),
          child: switch (state.status) {
            Status.initial || Status.loading => const _Loading(),
            Status.failure => _Unavailable(
              onRetry: context.read<DestinationWeatherCubit>().load,
              detail: kDebugMode ? state.failure : null,
            ),
            Status.ready => _Ready(state: state),
          },
        ),
      ],
    );
  }
}

class _Ready extends StatelessWidget {
  const _Ready({required this.state});

  final DestinationWeatherState state;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final WeatherReport report = state.report!;
    final WeatherNow now = report.current;
    final bool day = now.isDay ?? true;
    final WeatherAlert? alert = report.alerts.firstOrNull;
    final HourlyForecast? arrival = state.atArrival;
    final List<String> details = <String>[
      if (now.feelsLike case final double feels)
        'Sensación ${Formatters.degrees(feels)}',
      'Viento ${now.windSpeed.round()} km/h',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: <Widget>[
              SkyIcon(now.condition, day: day, size: 44),
              const SizedBox(width: 14),
              if (now.temperature case final double temperature) ...<Widget>[
                NumericText(
                  Formatters.degrees(temperature),
                  value: temperature,
                  style: text.displaySmall!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1.2,
                    height: 1,
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      now.description,
                      style: text.bodyLarge!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      details.join(' · '),
                      style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (alert != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: _AlertNote(alert: alert),
          ),
        if (report.hourly.isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 24),
              itemCount: report.hourly.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (BuildContext context, int index) => index == 0
                  ? _HourCell(
                      label: 'Ahora',
                      condition: now.condition,
                      day: day,
                      temperature: now.temperature,
                      highlighted: true,
                    )
                  : _HourCell.of(report.hourly[index - 1]),
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              DuotoneIcon(
                RoadwayIcons.carProfile,
                size: 24,
                color: palette.ink,
                secondaryColor: palette.routes.withValues(alpha: 0.5),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text:
                            'Si sales ahora, llegas a las '
                            '${Formatters.time(state.arrival!, minutes: true)}',
                        style: TextStyle(
                          color: palette.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(
                        text: arrival == null
                            ? '\nEl pronóstico por horas aún no llega tan lejos.'
                            : '\nAllá: ${arrival.description.toLowerCase()}'
                                  '${arrival.temperature == null ? '' : ', ${Formatters.degrees(arrival.temperature!)}'}.',
                      ),
                    ],
                  ),
                  style: text.bodyMedium!.copyWith(
                    color: palette.inkMuted,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HourCell extends StatelessWidget {
  const _HourCell({
    required this.label,
    required this.condition,
    required this.day,
    this.temperature,
    this.chance,
    this.highlighted = false,
  });

  factory _HourCell.of(HourlyForecast hour) => _HourCell(
    label: Formatters.time(hour.time),
    condition: hour.condition,
    day: hour.isDay ?? true,
    temperature: hour.temperature,
    chance: hour.precipitationChance,
  );

  final String label;
  final SkyCondition condition;
  final bool day;
  final double? temperature;

  /// Chance of rain, 0..100; shown from 20 %.
  final int? chance;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final int? chance = this.chance;
    return Container(
      width: 64,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: highlighted ? palette.surface : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted
              ? palette.outline
              : palette.outline.withValues(alpha: 0),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            style: text.labelMedium!.copyWith(
              color: highlighted ? palette.ink : palette.inkMuted,
              fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
          SkyIcon(condition, day: day, size: 26),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                temperature == null ? '–' : Formatters.degrees(temperature!),
                style: text.titleSmall!.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              Text(
                chance != null && chance >= 20 ? '$chance %' : ' ',
                style: text.labelSmall!.copyWith(color: palette.routes),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AlertNote extends StatelessWidget {
  const _AlertNote({required this.alert});

  final WeatherAlert alert;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final Color tone = alert.warning ? palette.fuel : palette.places;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          DuotoneIcon(RoadwayIcons.warningCircle, size: 20, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              alert.message,
              style: context.textTheme.bodyMedium!.copyWith(color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    Widget block(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
      ),
    );
    return Semantics(
      label: 'Cargando el pronóstico',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                block(44, 44),
                const SizedBox(width: 14),
                block(64, 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      block(140, 14),
                      const SizedBox(height: 8),
                      block(180, 12),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            block(double.infinity, 112),
          ],
        ),
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.onRetry, this.detail});

  final VoidCallback onRetry;

  /// The failure, shown in debug builds only.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: <Widget>[
          DuotoneIcon(RoadwayIcons.cloud, size: 24, color: palette.inkMuted),
          const SizedBox(width: 18),
          Expanded(
            child: Text(
              detail == null
                  ? 'El pronóstico no está disponible ahora.'
                  : 'El pronóstico no está disponible ahora. ($detail)',
              style: text.bodyMedium!.copyWith(color: palette.inkMuted),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
