import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/presentation/widgets/planner_format.dart';
import 'package:roadway/src/features/planner/presentation/widgets/trip_form.dart';
import 'package:roadway/src/features/weather/presentation/widgets/weather_glyphs.dart';
import 'package:roadway_icons/roadway_icons.dart';

const List<FontFeature> _tabular = <FontFeature>[FontFeature.tabularFigures()];

Color trafficColor(BuildContext context, TrafficLevel level) => switch (level) {
  TrafficLevel.light => context.palette.charging,
  TrafficLevel.moderate => context.palette.fuel,
  TrafficLevel.heavy => Theme.of(context).colorScheme.error,
  TrafficLevel.unknown => context.palette.inkMuted,
};

/// A small rounded label in a tint.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, required this.tint, this.icon});

  final String label;
  final Color tint;
  final DuotoneIconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            DuotoneIcon(
              icon!,
              size: 14,
              color: tint,
              secondaryColor: tint.withValues(alpha: 0.35),
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: context.textTheme.labelSmall!.copyWith(
              color: tint,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// One route option, to compare and choose: time with traffic, arrival,
/// distance, traffic and cost.
class RouteOptionCard extends StatelessWidget {
  const RouteOptionCard({
    super.key,
    required this.option,
    required this.index,
    required this.selected,
    required this.onPressed,
  });

  final RouteOption option;
  final int index;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Color traffic = trafficColor(context, option.traffic);
    final String summary = option.summary.isEmpty
        ? 'Ruta ${index + 1}'
        : option.summary;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.985,
      semanticLabel:
          '$summary, ${Formatters.duration(option.duration)}, '
          '${Formatters.money(option.cost)}${selected ? ', elegida' : ''}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? Color.alphaBlend(
                  palette.routes.withValues(alpha: 0.06),
                  palette.surface,
                )
              : palette.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? palette.routes : palette.outline,
            width: selected ? 1.6 : 1,
          ),
          boxShadow: selected ? palette.raised(0.6) : const <BoxShadow>[],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (option.fastest || option.cheapest)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    if (option.fastest)
                      Tag(
                        'Más rápida',
                        tint: palette.routes,
                        icon: RoadwayIcons.lightning,
                      ),
                    if (option.cheapest)
                      Tag(
                        'Más barata',
                        tint: palette.charging,
                        icon: RoadwayIcons.wallet,
                      ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        Formatters.duration(option.duration),
                        style: text.figureLarge.copyWith(color: palette.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Llegas ${Formatters.time(option.arrival, minutes: true)}'
                        ' · ${PlannerFormat.distance(option.distance.value)}',
                        style: text.bodyMedium!.copyWith(
                          color: palette.inkMuted,
                          fontFeatures: _tabular,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      Formatters.money(option.cost),
                      style: text.figure.copyWith(color: palette.ink),
                    ),
                    Text(
                      option.tollsUnpriced > 0
                          ? '+ peajes sin tarifa'
                          : 'energía y peajes',
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium!.copyWith(color: palette.ink),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                Tag(option.traffic.label, tint: traffic),
                if (option.delay.inMinutes >= 1)
                  Tag(
                    '+${Formatters.duration(option.delay)} por tráfico',
                    tint: traffic,
                    icon: RoadwayIcons.clock,
                  ),
                if (option.tolls.isNotEmpty)
                  Tag(
                    option.tolls.length == 1
                        ? '1 peaje'
                        : '${option.tolls.length} peajes',
                    tint: palette.lodging,
                    icon: RoadwayIcons.wallet,
                  ),
                if (option.alerts.isNotEmpty)
                  Tag(
                    option.alerts.length == 1
                        ? '1 alerta'
                        : '${option.alerts.length} alertas',
                    tint: Theme.of(context).colorScheme.error,
                    icon: RoadwayIcons.warningCircle,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What the chosen option costs: energy, each toll and the total.
class CostBreakdown extends StatelessWidget {
  const CostBreakdown({super.key, required this.option});

  final RouteOption option;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final EnergyUse energy = option.energy;
    final Color energyTint = energy.electric ? palette.charging : palette.fuel;
    return PlannerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _CostLine(
            icon: energy.electric
                ? RoadwayIcons.chargingStation
                : RoadwayIcons.gasPump,
            tint: energyTint,
            title: energy.electric ? 'Energía' : 'Combustible',
            detail: energy.stops > 0
                ? '${PlannerFormat.energy(energy)} · '
                      '${PlannerFormat.stops(energy)}'
                : PlannerFormat.energy(energy),
            amount: Formatters.money(energy.cost),
          ),
          const SizedBox(height: 14),
          _CostLine(
            icon: RoadwayIcons.wallet,
            tint: palette.lodging,
            title: 'Peajes',
            detail: Intl.plural(
              option.tolls.length,
              locale: Formatters.locale,
              zero: 'Sin peajes en esta ruta',
              one: '1 peaje',
              other: '${option.tolls.length} peajes',
            ),
            amount: Formatters.money(option.tollsTotal),
          ),
          if (option.tolls.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 56, top: 8),
              child: Column(
                children: <Widget>[
                  for (final TollCharge toll in option.tolls)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              toll.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall!.copyWith(
                                color: palette.inkMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            switch (toll.price) {
                              final Money price => Formatters.money(price),
                              null => 'sin tarifa',
                            },
                            style: text.bodySmall!.copyWith(
                              color: toll.price == null
                                  ? palette.inkMuted
                                  : palette.ink,
                              fontStyle: toll.price == null
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                              fontFeatures: _tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: palette.outline),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Total de esta ruta',
                  style: text.titleSmall!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                Formatters.money(option.cost),
                style: text.figure.copyWith(color: palette.ink),
              ),
            ],
          ),
          if (option.tollsUnpriced > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                option.tollsUnpriced == 1
                    ? 'No incluye 1 peaje sin tarifa publicada.'
                    : 'No incluye ${option.tollsUnpriced} peajes sin tarifa '
                          'publicada.',
                style: text.bodySmall!.copyWith(color: palette.inkMuted),
              ),
            ),
        ],
      ),
    );
  }
}

class _CostLine extends StatelessWidget {
  const _CostLine({
    required this.icon,
    required this.tint,
    required this.title,
    required this.detail,
    required this.amount,
  });

  final DuotoneIconData icon;
  final Color tint;
  final String title;
  final String detail;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Row(
      children: <Widget>[
        TintedIcon(icon, tint: tint),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: text.bodyLarge!.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                detail,
                style: text.bodySmall!.copyWith(
                  color: palette.inkMuted,
                  fontFeatures: _tabular,
                ),
              ),
            ],
          ),
        ),
        Text(
          amount,
          style: text.bodyLarge!.copyWith(
            color: palette.ink,
            fontWeight: FontWeight.w600,
            fontFeatures: _tabular,
          ),
        ),
      ],
    );
  }
}

/// The weather at points along the route, at the hour the traveller passes.
class RouteWeatherStrip extends StatelessWidget {
  const RouteWeatherStrip({super.key, required this.weather});

  final List<RouteWeather> weather;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return SizedBox(
      height: 128,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: weather.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (BuildContext context, int index) {
          final RouteWeather stop = weather[index];
          final String label = switch (index) {
            0 => 'Salida',
            _ when index == weather.length - 1 => 'Llegada',
            _ => Formatters.time(stop.eta, minutes: true),
          };
          return Container(
            width: 92,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.outline),
            ),
            child: Column(
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall!.copyWith(
                    color: palette.inkMuted,
                    fontFeatures: _tabular,
                  ),
                ),
                const SizedBox(height: 8),
                SkyIcon(
                  stop.condition,
                  day: stop.isDay ?? true,
                  size: 30,
                  semanticLabel: stop.description,
                ),
                const SizedBox(height: 8),
                Text(switch (stop.temperature) {
                  final double celsius => Formatters.degrees(celsius),
                  null => '–',
                }, style: text.figure.copyWith(color: palette.ink)),
                if (stop.precipitationChance case final int chance
                    when chance >= 20)
                  Text(
                    '$chance % lluvia',
                    style: text.labelSmall!.copyWith(color: palette.routes),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Alerts of the chosen option (storms, heat...).
class RouteAlerts extends StatelessWidget {
  const RouteAlerts({super.key, required this.alerts});

  final List<RouteAlert> alerts;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final Color error = Theme.of(context).colorScheme.error;
    return Column(
      children: <Widget>[
        for (final RouteAlert alert in alerts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (alert.warning ? error : palette.fuel).withValues(
                  alpha: 0.1,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  DuotoneIcon(
                    RoadwayIcons.warningCircle,
                    size: 22,
                    color: alert.warning ? error : palette.fuel,
                    secondaryColor: (alert.warning ? error : palette.fuel)
                        .withValues(alpha: 0.35),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${alert.message} · desde las '
                      '${Formatters.time(alert.from, minutes: true)}',
                      style: context.textTheme.bodyMedium!.copyWith(
                        color: palette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
