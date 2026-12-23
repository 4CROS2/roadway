import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/network_photo.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/destination/domain/entity/destination.dart';
import 'package:roadway/src/features/home/presentation/cubit/home_cubit.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_sections.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_estimate.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// A destination, listing-style: the photo flies in from the card and
/// stretches when pulled, the drive and its cost for the traveller's car
/// follow, and the price and the action stay pinned at the bottom.
class DestinationPage extends StatelessWidget {
  const DestinationPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeState>(
      bloc: sl<HomeCubit>(),
      builder: (BuildContext context, HomeState state) {
        if (state is! HomeLoaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        final Destination? destination = state.snapshot.inspiration
            .where((Destination d) => d.id == id)
            .firstOrNull;
        if (destination == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Este destino ya no está')),
          );
        }
        return _DestinationView(
          destination: destination,
          estimate: state.estimates[id],
          vehicle: state.snapshot.vehicle,
          home: state.snapshot.home,
        );
      },
    );
  }
}

class _DestinationView extends StatelessWidget {
  const _DestinationView({
    required this.destination,
    required this.estimate,
    required this.vehicle,
    required this.home,
  });

  final Destination destination;
  final TripEstimate? estimate;
  final Vehicle vehicle;
  final String home;

  static const double _photoHeight = 380;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Animation<double> route =
        ModalRoute.of(context)?.animation ??
        const AlwaysStoppedAnimation<double>(1);

    return Scaffold(
      backgroundColor: palette.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: <Widget>[
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: _photoHeight,
            backgroundColor: palette.background,
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: false,
            leading: _CircleButton(
              glyph: AppGlyph.back,
              label: 'Volver',
              onPressed: () => context.pop(),
            ),
            actions: <Widget>[
              _CircleButton(
                glyph: AppGlyph.share,
                label: 'Compartir',
                onPressed: () {},
              ),
              _CircleButton(
                glyph: AppGlyph.heart,
                label: 'Guardar',
                onPressed: () {},
              ),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const <StretchMode>[StretchMode.zoomBackground],
              background: NetworkPhoto(
                photo: destination.photo,
                heroTag: DestinationCard.heroTag(destination),
                semanticLabel: 'Foto de ${destination.name}',
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _RiseIn(
              animation: route,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 140),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      destination.name,
                      style: text.headlineSmall!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${destination.region} · a '
                      '${Formatters.kilometers(destination.distance)} km '
                      'de $home',
                      style: text.bodyLarge!.copyWith(color: palette.inkMuted),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      destination.summary,
                      style: text.bodyLarge!.copyWith(
                        color: palette.ink,
                        height: 1.5,
                      ),
                    ),
                    _Divider(color: palette.outline),
                    Text(
                      'El viaje en tu ${vehicle.name}',
                      style: text.titleMedium!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _Fact(
                      glyph: AppGlyph.clock,
                      title: Formatters.duration(destination.drive),
                      detail: 'Manejando, sin contar paradas',
                    ),
                    if (estimate != null) ...<Widget>[
                      _Fact(
                        glyph: AppGlyph.fuel,
                        title:
                            '${Formatters.integer(estimate!.energy)} '
                            '${vehicle.energy.capacityUnit} · '
                            '${Formatters.money(estimate!.cost)}',
                        detail:
                            '${vehicle.energy.label} para la ida, a '
                            '${Formatters.decimal(vehicle.efficiency)} '
                            '${vehicle.energy.efficiencyUnit}',
                      ),
                      _Fact(
                        glyph: AppGlyph.gauge,
                        title: estimate!.energyStops == 0
                            ? 'Sin paradas para tanquear'
                            : estimate!.energyStops == 1
                            ? '1 parada para tanquear'
                            : '${estimate!.energyStops} paradas para tanquear',
                        detail:
                            'Saliendo con el tanque lleno: '
                            '${Formatters.kilometers(vehicle.range)} km de '
                            'autonomía',
                      ),
                    ],
                    _Divider(color: palette.outline),
                    Text(
                      'Foto de ${destination.photo.author} en Unsplash',
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BookingBar(
        estimate: estimate,
        energy: vehicle.energy,
        onPlan: () => context.go('/search'),
      ),
    );
  }
}

/// Content that rises a few points and fades in as the page arrives, after
/// the photo has started its flight.
class _RiseIn extends StatelessWidget {
  const _RiseIn({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Animation<double> curved = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.glyph,
    required this.label,
    required this.onPressed,
  });

  final AppGlyph glyph;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Pressable(
        onPressed: onPressed,
        pressedScale: 0.9,
        semanticLabel: label,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: palette.surface,
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.shadow.withValues(alpha: 0.14),
                offset: const Offset(0, 2),
                blurRadius: 6,
              ),
            ],
          ),
          child: AppGlyphIcon(glyph, size: 18, color: palette.ink),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.glyph, required this.title, required this.detail});

  final AppGlyph glyph;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppGlyphIcon(glyph, size: 24, color: palette.ink),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: text.bodyLarge!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                Text(
                  detail,
                  style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Divider(height: 1, color: color),
  );
}

class _BookingBar extends StatelessWidget {
  const _BookingBar({
    required this.estimate,
    required this.energy,
    required this.onPlan,
  });

  final TripEstimate? estimate;
  final EnergySource energy;
  final VoidCallback onPlan;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
          child: Row(
            children: <Widget>[
              Expanded(
                child: estimate == null
                    ? const SizedBox.shrink()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            Formatters.money(estimate!.cost),
                            style: text.titleMedium!.copyWith(
                              color: palette.ink,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            '${energy.label}, solo ida',
                            style: text.bodySmall!.copyWith(
                              color: palette.inkMuted,
                            ),
                          ),
                        ],
                      ),
              ),
              Pressable(
                onPressed: onPlan,
                semanticLabel: 'Planear viaje',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: palette.routes,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Planear viaje',
                    style: text.titleSmall!.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
