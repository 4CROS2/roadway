import 'package:roadway/src/core/state/status.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/numeric_text.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/auth/presentation/widgets/auth_failure_note.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/profile/domain/usecase/profile_usecase.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/cubit/vehicle_editor_cubit.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway/src/features/register/presentation/cubit/register_cubit.dart';
import 'package:roadway/src/features/register/presentation/widgets/search_picker.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/repository/vehicle_catalog_repository.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_models.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';
import 'package:roadway/src/features/vehicle/presentation/widgets/vehicle_model_view.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Adds or changes the traveller's vehicle, from the profile.
class VehicleEditorPage extends StatelessWidget {
  const VehicleEditorPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ProfileCubit profile = sl<ProfileCubit>();
    return BlocProvider<VehicleEditorCubit>(
      create: (_) => VehicleEditorCubit(
        usecase: sl<ProfileUsecase>(),
        catalog: sl<VehicleCatalogRepository>(),
        session: sl<SessionCubit>(),
        profile: profile,
        original: profile.state.vehicle,
      )..start(),
      child: const _VehicleEditorView(),
    );
  }
}

class _VehicleEditorView extends StatelessWidget {
  const _VehicleEditorView();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final VehicleEditorCubit cubit = context.read<VehicleEditorCubit>();
    final VehicleEditorState state = context.watch<VehicleEditorCubit>().state;
    final Vehicle draft = state.draft;
    final VehicleModelAsset? model = VehicleModels.of(draft);
    final bool electric = draft.energy == EnergySource.electric;

    Future<void> save() async {
      await cubit.save();
      if (cubit.state.status == Status.ready && context.mounted) {
        context.pop();
      }
    }

    return ProfileSubpage(
      title: state.original == null ? 'Añadir vehículo' : 'Editar vehículo',
      actions: <Widget>[
        IconButton(
          tooltip: 'Deshacer',
          onPressed: cubit.canUndo && !state.saving ? cubit.undo : null,
          icon: const Icon(Icons.undo_rounded),
          color: palette.ink,
        ),
        IconButton(
          tooltip: 'Rehacer',
          onPressed: cubit.canRedo && !state.saving ? cubit.redo : null,
          icon: const Icon(Icons.redo_rounded),
          color: palette.ink,
        ),
      ],
      bottomBar: PrimaryButton(
        label: 'Guardar vehículo',
        busy: state.saving,
        onPressed: state.complete ? save : null,
      ),
      children: <Widget>[
        SizedBox(
          height: 200,
          child: VehicleModelView(
            key: ValueKey<String>('${draft.make}|${draft.model}'),
            paint: Color(state.paint.argb),
            silhouette: VehicleSilhouettes.of(draft),
            mesh: model == null ? null : VehicleModels.preview(model),
            semanticLabel: state.complete
                ? '${draft.name} en ${state.paint.name.toLowerCase()}'
                : 'Vista previa del vehículo',
            initialYaw: 0.7,
            pitch: 0.16,
          ),
        ),
        _PaintRow(
          paints: state.paints,
          selected: state.paint,
          onChosen: cubit.paintChosen,
        ),
        const SizedBox(height: 20),
        ProfileCard(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            children: <Widget>[
              _ChoiceRow(
                label: 'Año',
                value: '${state.year}',
                onPressed: () async {
                  final int? year = await showSearchPicker<int>(
                    context,
                    title: 'Año del modelo',
                    items: state.years,
                    labelOf: (int y) => '$y',
                    selected: state.year,
                    searchable: false,
                  );
                  if (year != null) cubit.yearChosen(year);
                },
              ),
              if (!state.catalogDown) ...<Widget>[
                _ChoiceRow(
                  label: 'Marca',
                  value: state.make,
                  loading: state.loadingCatalog && state.makes == null,
                  onPressed: state.makes == null
                      ? null
                      : () async {
                          final String? make = await showSearchPicker<String>(
                            context,
                            title: 'Marca',
                            items: state.makes!,
                            labelOf: (String m) => m,
                            selected: state.make,
                            featured: state.popularMakes,
                            allTitle: 'Todas las marcas',
                            custom: (String typed) => typed,
                          );
                          if (make != null) cubit.makeChosen(make);
                        },
                ),
                _ChoiceRow(
                  label: 'Modelo',
                  value: state.model,
                  last: true,
                  loading:
                      state.loadingCatalog &&
                      state.make != null &&
                      state.models == null,
                  onPressed: state.models == null
                      ? null
                      : () async {
                          final String? chosen = await showSearchPicker<String>(
                            context,
                            title: '${state.make} ${state.year}',
                            items: state.models!,
                            labelOf: (String m) => m,
                            selected: state.model,
                            // Models newer than the catalog, or makes it
                            // has no models for, are typed.
                            custom: (String typed) => typed,
                            emptyHint:
                                'No tenemos modelos de ${state.make} '
                                '${state.year}. Escribe el tuyo arriba.',
                          );
                          if (chosen != null) {
                            await cubit.modelChosen(chosen);
                          }
                        },
                ),
              ],
            ],
          ),
        ),
        if (state.catalogDown) ...<Widget>[
          const SizedBox(height: 16),
          _TypedVehicle(
            make: state.make,
            model: state.model,
            onMake: cubit.makeTyped,
            onModel: cubit.modelTyped,
          ),
        ],
        const SizedBox(height: 24),
        Text(
          'Energía',
          style: text.titleSmall!.copyWith(
            color: palette.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final EnergySource source in EnergySource.values)
              _Chip(
                label: source.label,
                selected: draft.energy == source,
                onPressed: state.specs?.energy == null
                    ? () => cubit.energyChosen(source)
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'Ajustes finos',
          style: text.titleSmall!.copyWith(
            color: palette.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Si conoces las cifras reales de tu vehículo, ajústalas.',
          style: text.bodySmall!.copyWith(color: palette.inkMuted),
        ),
        const SizedBox(height: 10),
        ProfileCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: <Widget>[
              _Stepper(
                icon: electric ? RoadwayIcons.lightning : RoadwayIcons.gasPump,
                tone: electric ? palette.charging : palette.fuel,
                label: electric ? 'Batería' : 'Tanque',
                value:
                    '${Formatters.integer(draft.capacity)} '
                    '${draft.energy.capacityUnit}',
                amount: draft.capacity,
                onDecrease: () => cubit.adjustCapacity(-1),
                onIncrease: () => cubit.adjustCapacity(1),
              ),
              const ProfileDivider(),
              _Stepper(
                icon: RoadwayIcons.gauge,
                tone: palette.places,
                label: 'Consumo',
                value:
                    '${Formatters.decimal(draft.efficiency)} '
                    '${draft.energy.efficiencyUnit}',
                amount: draft.efficiency,
                onDecrease: () => cubit.adjustEfficiency(-1),
                onIncrease: () => cubit.adjustEfficiency(1),
              ),
              const ProfileDivider(),
              ProfileRow(
                icon: RoadwayIcons.route,
                tone: palette.routes,
                title: 'Autonomía',
                detail: 'Con el tanque lleno',
                trailing: NumericText(
                  '${Formatters.kilometers(draft.range)} km',
                  value: draft.range.value,
                  style: text.figure.copyWith(color: palette.ink),
                ),
              ),
            ],
          ),
        ),
        if (state.failure != null) ...<Widget>[
          const SizedBox(height: 16),
          AuthFailureNote(state.failure!),
        ],
      ],
    );
  }
}

/// Make and model typed by hand while the catalog is down.
class _TypedVehicle extends StatefulWidget {
  const _TypedVehicle({
    required this.make,
    required this.model,
    required this.onMake,
    required this.onModel,
  });

  final String? make;
  final String? model;
  final ValueChanged<String> onMake;
  final ValueChanged<String> onModel;

  @override
  State<_TypedVehicle> createState() => _TypedVehicleState();
}

class _TypedVehicleState extends State<_TypedVehicle> {
  late final TextEditingController _make = TextEditingController(
    text: widget.make,
  );
  late final TextEditingController _model = TextEditingController(
    text: widget.model,
  );

  @override
  void dispose() {
    _make.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        RoadwayTextField(
          label: 'Marca',
          controller: _make,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          onChanged: widget.onMake,
        ),
        const SizedBox(height: 12),
        RoadwayTextField(
          label: 'Modelo',
          controller: _model,
          textCapitalization: TextCapitalization.words,
          onChanged: widget.onModel,
        ),
        const SizedBox(height: 10),
        Text(
          'No pudimos cargar el catálogo; escribe la marca y el modelo.',
          style: context.textTheme.bodySmall!.copyWith(color: palette.inkMuted),
        ),
      ],
    );
  }
}

/// A row with a label, the chosen value and a chevron, opening a picker.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.value,
    required this.onPressed,
    this.loading = false,
    this.last = false,
  });

  final String label;
  final String? value;
  final VoidCallback? onPressed;
  final bool loading;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final bool enabled = onPressed != null;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.99,
      semanticLabel: '$label${value == null ? '' : ', $value'}',
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: last
              ? null
              : Border(bottom: BorderSide(color: palette.outline)),
        ),
        child: Row(
          children: <Widget>[
            Text(
              label,
              style: text.bodyLarge!.copyWith(
                color: enabled ? palette.ink : palette.inkMuted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: loading
                  ? Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.inkMuted,
                        ),
                      ),
                    )
                  : Text(
                      value ?? 'Elegir',
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyLarge!.copyWith(
                        color: value == null ? palette.inkMuted : palette.ink,
                        fontWeight: value == null
                            ? FontWeight.w400
                            : FontWeight.w600,
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            DuotoneIcon(
              RoadwayIcons.caretRight,
              size: 18,
              color: enabled ? palette.ink : palette.outline,
            ),
          ],
        ),
      ),
    );
  }
}

/// A figure with buttons to lower or raise it.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.icon,
    required this.tone,
    required this.label,
    required this.value,
    required this.amount,
    required this.onDecrease,
    required this.onIncrease,
  });

  final DuotoneIconData icon;
  final Color tone;
  final String label;
  final String value;

  /// The figure in [value], so its digits roll the right way.
  final double amount;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    Widget button(IconData glyph, String semantic, VoidCallback onPressed) =>
        Pressable(
          onPressed: onPressed,
          pressedScale: 0.88,
          semanticLabel: '$semantic $label',
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(glyph, size: 20, color: tone),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          IconBadge(icon, tone: tone),
          const SizedBox(width: 14),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: text.bodySmall!.copyWith(color: palette.inkMuted),
                  ),
                  NumericText(
                    value,
                    value: amount,
                    style: text.figure.copyWith(color: palette.ink),
                  ),
                ],
              ),
            ),
          ),
          button(Icons.remove_rounded, 'Bajar', onDecrease),
          const SizedBox(width: 8),
          button(Icons.add_rounded, 'Subir', onIncrease),
        ],
      ),
    );
  }
}

class _PaintRow extends StatelessWidget {
  const _PaintRow({
    required this.paints,
    required this.selected,
    required this.onChosen,
  });

  final List<PaintOption> paints;
  final PaintOption selected;
  final ValueChanged<PaintOption> onChosen;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Column(
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            for (final PaintOption paint in paints)
              Semantics(
                selected: paint == selected,
                child: Pressable(
                  onPressed: () => onChosen(paint),
                  pressedScale: 0.88,
                  semanticLabel: paint.name,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: paint == selected
                            ? palette.ink
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(paint.argb),
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.outline),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          selected.name,
          style: context.textTheme.bodySmall!.copyWith(color: palette.inkMuted),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Semantics(
      selected: selected,
      child: Pressable(
        onPressed: onPressed,
        pressedScale: 0.94,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? palette.routes.withValues(alpha: 0.12)
                : palette.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? palette.routes : palette.outline,
            ),
          ),
          child: Text(
            label,
            style: context.textTheme.bodyMedium!.copyWith(
              color: selected ? palette.routes : palette.ink,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
