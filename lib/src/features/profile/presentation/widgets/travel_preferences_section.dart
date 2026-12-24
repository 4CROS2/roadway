import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/profile/domain/entity/travel_preferences.dart';
import 'package:roadway/src/features/profile/presentation/cubit/travel_preferences_cubit.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway_icons/roadway_icons.dart';

extension on EnergySource {
  /// "Precio de la gasolina".
  String get priceTitle => switch (this) {
    EnergySource.gasoline || EnergySource.hybrid => 'Precio de la gasolina',
    EnergySource.diesel => 'Precio del diésel',
    EnergySource.electric => 'Precio de la energía',
  };

  /// "/L" or "/kWh".
  String get priceUnit => '/$capacityUnit';
}

/// Energy price, toll category and tolls to avoid, as the planner will use
/// them. The price shown is for [energy], the traveller's vehicle's.
class TravelPreferencesSection extends StatelessWidget {
  const TravelPreferencesSection({
    super.key,
    required this.cubit,
    required this.energy,
  });

  final TravelPreferencesCubit cubit;
  final EnergySource energy;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return BlocProvider<TravelPreferencesCubit>.value(
      value: cubit,
      child: Builder(
        builder: (BuildContext context) {
          final TravelPreferencesState state = context
              .watch<TravelPreferencesCubit>()
              .state;

          final TravelPreferences preferences = state.preferences;
          return ProfileCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Column(
              children: <Widget>[
                ProfileRow(
                  icon: energy == EnergySource.electric
                      ? RoadwayIcons.lightning
                      : RoadwayIcons.gasPump,
                  tone: energy == EnergySource.electric
                      ? palette.charging
                      : palette.fuel,
                  title: energy.priceTitle,
                  detail: 'Para estimar el costo de cada viaje',
                  value:
                      '${Formatters.money(preferences.priceFor(energy))}'
                      '${energy.priceUnit}',
                  onPressed: () => _editPrice(context, preferences),
                ),
                const ProfileDivider(),
                ProfileRow(
                  icon: RoadwayIcons.wallet,
                  tone: palette.places,
                  title: 'Categoría de peaje',
                  detail: preferences.tollCategory.description,
                  value: preferences.tollCategory.code,
                  onPressed: () => _pickCategory(context, preferences),
                ),
                const ProfileDivider(),
                ProfileRow(
                  icon: RoadwayIcons.route,
                  tone: palette.routes,
                  title: 'Evitar peajes',
                  detail: 'Lo tendremos en cuenta al planear tus rutas',
                  trailing: Switch.adaptive(
                    value: preferences.avoidTolls,
                    activeTrackColor: palette.routes,
                    onChanged: cubit.changeAvoidTolls,
                  ),
                ),
                if (state.status == TravelPreferencesStatus.failure)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'No pudimos guardar el cambio en este teléfono; se '
                      'usará solo mientras la app siga abierta.',
                      style: context.textTheme.bodySmall!.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _editPrice(BuildContext context, TravelPreferences preferences) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => BlocProvider<TravelPreferencesCubit>.value(
        value: cubit,
        child: _PriceSheet(
          cubit: cubit,
          energy: energy,
          current: preferences.pesosFor(energy),
        ),
      ),
    );
  }

  Future<void> _pickCategory(
    BuildContext context,
    TravelPreferences preferences,
  ) async {
    final TollCategory? category = await showModalBottomSheet<TollCategory>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CategorySheet(selected: preferences.tollCategory),
    );
    if (category != null) await cubit.changeTollCategory(category);
  }
}

class _PriceSheet extends StatefulWidget {
  const _PriceSheet({
    required this.cubit,
    required this.energy,
    required this.current,
  });

  final TravelPreferencesCubit cubit;
  final EnergySource energy;
  final int current;

  @override
  State<_PriceSheet> createState() => _PriceSheetState();
}

class _PriceSheetState extends State<_PriceSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: '${widget.current}',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.cubit.changePrice(
      widget.energy,
      int.tryParse(_controller.text) ?? 0,
    );
    final bool refused =
        widget.cubit.state.status == TravelPreferencesStatus.invalidPrice;
    if (!refused && mounted) Navigator.of(context).pop();
  }

  Future<void> _reset() async {
    await widget.cubit.resetPrice(widget.energy);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final int reference = TravelPreferences.defaultPesosFor(widget.energy);
    final String unit = widget.energy.capacityUnit;
    final bool invalid = context.select<TravelPreferencesCubit, bool>(
      (TravelPreferencesCubit cubit) =>
          cubit.state.status == TravelPreferencesStatus.invalidPrice,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            widget.energy.priceTitle,
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'En pesos por ${unit == 'L' ? 'litro' : 'kWh'}. Referencia: '
            '${Formatters.money(Money.units(reference, 'COP', fractionDigits: 0))}'
            '/$unit.',
            style: text.bodyMedium!.copyWith(color: palette.inkMuted),
          ),
          const SizedBox(height: 18),
          RoadwayTextField(
            label: 'Pesos por ${unit == 'L' ? 'litro' : 'kWh'}',
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            errorText: invalid
                ? 'Escribe un precio entre '
                      '${Formatters.integer(TravelPreferences.minimumPrice)} y '
                      '${Formatters.integer(TravelPreferences.maximumPrice)}'
                : null,
            onChanged: (_) => widget.cubit.priceEdited(),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Guardar', onPressed: _save),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _reset,
            style: TextButton.styleFrom(foregroundColor: palette.ink),
            child: Text(
              'Usar el precio de referencia',
              style: text.titleSmall!.copyWith(
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategorySheet extends StatelessWidget {
  const _CategorySheet({required this.selected});

  final TollCategory selected;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      children: <Widget>[
        Text(
          'Categoría de peaje',
          style: text.titleLarge!.copyWith(
            color: palette.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Cada peaje cobra según la clase de vehículo y sus ejes. Un carro '
          'particular, camioneta o campero es categoría I.',
          style: text.bodyMedium!.copyWith(color: palette.inkMuted),
        ),
        const SizedBox(height: 16),
        for (final TollCategory category in TollCategory.values) ...<Widget>[
          _CategoryOption(
            category: category,
            selected: category == selected,
            onPressed: () => Navigator.of(context).pop(category),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _CategoryOption extends StatelessWidget {
  const _CategoryOption({
    required this.category,
    required this.selected,
    required this.onPressed,
  });

  final TollCategory category;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Color tone = selected ? palette.places : palette.inkMuted;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onPressed: onPressed,
        pressedScale: 0.98,
        semanticLabel: 'Categoría ${category.code}, ${category.description}',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? palette.places.withValues(alpha: 0.10)
                : palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? palette.places : palette.outline,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  category.code,
                  style: text.titleMedium!.copyWith(
                    color: selected ? palette.places : palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  category.description,
                  style: text.bodyMedium!.copyWith(
                    color: palette.ink,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (selected)
                DuotoneIcon(
                  RoadwayIcons.check,
                  size: 20,
                  color: palette.places,
                  secondaryColor: Colors.transparent,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
