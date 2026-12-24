import 'package:roadway/src/core/state/status.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/page/profile_routes.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_models.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';
import 'package:roadway/src/features/vehicle/presentation/widgets/vehicle_model_view.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The traveller's vehicle: a small 3D view, what it is and the figures
/// every plan uses. Without one, an invitation to add it.
class VehicleSummaryCard extends StatelessWidget {
  const VehicleSummaryCard({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final ProfileState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final Vehicle? vehicle = state.vehicle;
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: switch (state.status) {
        _ when vehicle != null => _Loaded(vehicle: vehicle),
        Status.initial || Status.loading => const _Loading(),
        Status.failure => _Message(
          icon: RoadwayIcons.warningCircle,
          title: 'No pudimos cargar tu vehículo',
          detail: 'Revisa tu conexión e inténtalo de nuevo.',
          action: 'Reintentar',
          onPressed: onRetry,
        ),
        Status.ready => _Message(
          icon: RoadwayIcons.car,
          title: 'Aún no tienes vehículo',
          detail:
              'Añádelo para calcular autonomía, paradas y el costo de '
              'cada viaje.',
          action: 'Añadir vehículo',
          onPressed: () => context.push(ProfileRoutes.vehicleEditor),
        ),
      },
    );
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final VehicleModelAsset? model = VehicleModels.of(vehicle);
    final Color energyTone = vehicle.energy == EnergySource.electric
        ? palette.charging
        : palette.fuel;
    return ProfileCard(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 150,
            child: VehicleModelView(
              key: ValueKey<String>(
                '${vehicle.name}|${vehicle.year}|${vehicle.paintArgb}',
              ),
              paint: Color(vehicle.paintArgb),
              silhouette: VehicleSilhouettes.of(vehicle),
              mesh: model == null ? null : VehicleModels.preview(model),
              semanticLabel: '${vehicle.name} ${vehicle.year}',
              initialYaw: 0.7,
              pitch: 0.18,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            vehicle.name,
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              _Tag(label: '${vehicle.year}', tone: palette.inkMuted),
              const SizedBox(width: 8),
              _Tag(label: vehicle.energy.label, tone: energyTone),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(
                  icon: RoadwayIcons.route,
                  tone: palette.routes,
                  value: Formatters.kilometers(vehicle.range),
                  unit: 'km',
                  label: 'Autonomía',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Figure(
                  icon: vehicle.energy == EnergySource.electric
                      ? RoadwayIcons.lightning
                      : RoadwayIcons.gasPump,
                  tone: energyTone,
                  value: Formatters.integer(vehicle.capacity),
                  unit: vehicle.energy.capacityUnit,
                  label: vehicle.energy == EnergySource.electric
                      ? 'Batería'
                      : 'Tanque',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Figure(
                  icon: RoadwayIcons.gauge,
                  tone: palette.places,
                  value: Formatters.decimal(vehicle.efficiency),
                  unit: vehicle.energy.efficiencyUnit,
                  label: 'Consumo',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          OutlinedActionButton(
            label: 'Editar vehículo',
            icon: DuotoneIcon(
              RoadwayIcons.steeringWheel,
              color: palette.ink,
              secondaryColor: palette.routes.withValues(alpha: 0.45),
            ),
            onPressed: () => context.push(ProfileRoutes.vehicleEditor),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.tone});

  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: context.textTheme.labelMedium!.copyWith(
          color: tone,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// One figure of the vehicle: badge, number with its unit, and what it is.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.icon,
    required this.tone,
    required this.value,
    required this.unit,
    required this.label,
  });

  final DuotoneIconData icon;
  final Color tone;
  final String value;
  final String unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            IconBadge(icon, tone: tone, size: 32),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(text: value),
                  TextSpan(
                    text: ' $unit',
                    style: text.unit.copyWith(color: palette.inkMuted),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.figure.copyWith(color: palette.ink),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall!.copyWith(color: palette.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return ProfileCard(
      child: SizedBox(
        height: 120,
        child: Center(
          child: SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: palette.inkMuted,
              semanticsLabel: 'Cargando tu vehículo',
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.detail,
    required this.action,
    required this.onPressed,
  });

  final DuotoneIconData icon;
  final String title;
  final String detail;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return ProfileCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          IconBadge(icon, tone: palette.routes, size: 48),
          const SizedBox(height: 14),
          Text(
            title,
            style: text.titleMedium!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail,
            style: text.bodyMedium!.copyWith(color: palette.inkMuted),
          ),
          const SizedBox(height: 18),
          Pressable(
            onPressed: onPressed,
            pressedScale: 0.97,
            semanticLabel: action,
            child: Container(
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.routes,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                action,
                style: text.titleSmall!.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
