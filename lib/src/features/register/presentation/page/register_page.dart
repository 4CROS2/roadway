import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/auth/presentation/widgets/auth_failure_note.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/register/presentation/cubit/register_cubit.dart';
import 'package:roadway/src/features/register/presentation/widgets/search_picker.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/repository/vehicle_catalog_repository.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_models.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/vehicle/presentation/widgets/vehicle_model_view.dart';
import 'package:roadway_icons/roadway_icons.dart';

class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<RegisterCubit>(
      create: (_) => RegisterCubit(
        usecase: sl<AuthUsecase>(),
        catalog: sl<VehicleCatalogRepository>(),
        session: sl<SessionCubit>(),
      ),
      child: const _RegisterView(),
    );
  }
}

class _RegisterView extends StatelessWidget {
  const _RegisterView();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Builder(
      builder: (BuildContext context) {
        // Rebuilds only when these change.
        context.select((RegisterCubit cubit) => cubit.state.step);
        final RegisterState state = context.read<RegisterCubit>().state;

        final bool vehicle = state.step == RegisterStep.vehicle;
        return Scaffold(
          backgroundColor: palette.background,
          appBar: AppBar(
            backgroundColor: palette.background,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            // Once the account exists there is no going back to create it.
            automaticallyImplyLeading: !vehicle,
            leading: vehicle
                ? null
                : IconButton(
                    tooltip: 'Volver',
                    icon: DuotoneIcon(
                      RoadwayIcons.arrowLeft,
                      color: palette.ink,
                    ),
                    onPressed: () => context.pop(),
                  ),
            title: _StepBar(step: state.step),
            centerTitle: true,
          ),
          body: SafeArea(
            top: false,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 360),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (Widget child, Animation<double> animation) =>
                  FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.08, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
              child: vehicle
                  ? const _VehicleStep(key: ValueKey<String>('vehicle'))
                  : const _AccountStep(key: ValueKey<String>('account')),
            ),
          ),
        );
      },
    );
  }
}

/// Two segments that fill as the steps advance.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.step});

  final RegisterStep step;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    Widget segment(bool filled) => Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        height: 4,
        decoration: BoxDecoration(
          color: filled ? palette.ink : palette.outline,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
    return Semantics(
      label: 'Paso ${step.index + 1} de 2',
      child: SizedBox(
        width: 120,
        child: Row(
          children: <Widget>[
            segment(true),
            const SizedBox(width: 6),
            segment(step == RegisterStep.vehicle),
          ],
        ),
      ),
    );
  }
}

class _AccountStep extends StatelessWidget {
  const _AccountStep({super.key});

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final RegisterCubit cubit = context.read<RegisterCubit>();
    final RegisterState state = context.watch<RegisterCubit>().state;
    // Sign in with Apple only on Apple devices.
    final bool apple = Theme.of(context).platform == TargetPlatform.iOS;
    return BlocListener<RegisterCubit, RegisterState>(
      listenWhen: (RegisterState before, RegisterState now) =>
          now.ready && !before.ready,
      listener: (BuildContext context, _) => context.go('/home'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
        children: <Widget>[
          Text(
            'Crea tu cuenta',
            style: text.headlineSmall!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Después eliges tu vehículo: con él calculamos autonomía, '
            'paradas y costo de cada viaje.',
            style: text.bodyLarge!.copyWith(color: palette.inkMuted),
          ),
          const SizedBox(height: 28),
          AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                RoadwayTextField(
                  label: 'Nombre',
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const <String>[AutofillHints.name],
                  onChanged: cubit.nameChanged,
                  errorText: state.nameError,
                ),
                const SizedBox(height: 12),
                RoadwayTextField(
                  label: 'Correo',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.email],
                  onChanged: cubit.emailChanged,
                  errorText: state.emailError,
                ),
                const SizedBox(height: 12),
                _NewPasswordField(
                  onChanged: cubit.passwordChanged,
                  onSubmitted: (_) => cubit.createAccount(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _Rule(
            label: 'Al menos ${AuthUsecase.minimumPasswordLength} caracteres',
            met: !state.unmetRules.contains(PasswordRule.length),
            strong: state.showErrors,
          ),
          const SizedBox(height: 6),
          _Rule(
            label: 'Letras y números',
            met: !state.unmetRules.contains(PasswordRule.lettersAndDigits),
            strong: state.showErrors,
          ),
          if (state.failure != null) ...<Widget>[
            const SizedBox(height: 18),
            AuthFailureNote(state.failure!),
          ],
          const SizedBox(height: 28),
          PrimaryButton(
            label: 'Crear cuenta',
            busy: state.busy,
            onPressed: cubit.createAccount,
          ),
          const SizedBox(height: 28),
          const LabelledDivider('o regístrate con'),
          const SizedBox(height: 20),
          if (apple) ...<Widget>[
            OutlinedActionButton(
              label: 'Continuar con Apple',
              icon: const DuotoneIcon(RoadwayIcons.appleLogo),
              busy: state.socialBusy == SocialProvider.apple,
              onPressed: () => cubit.signUpWith(SocialProvider.apple),
            ),
            const SizedBox(height: 12),
          ],
          OutlinedActionButton(
            label: 'Continuar con Google',
            icon: const DuotoneIcon(RoadwayIcons.googleLogo),
            busy: state.socialBusy == SocialProvider.google,
            onPressed: () => cubit.signUpWith(SocialProvider.google),
          ),
          const SizedBox(height: 18),
          Center(
            child: TextButton(
              onPressed: () => context.pop(),
              style: TextButton.styleFrom(foregroundColor: palette.ink),
              child: Text(
                '¿Ya tienes cuenta? Inicia sesión',
                style: text.bodyMedium!.copyWith(
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.label, required this.met, required this.strong});

  final String label;
  final bool met;

  /// After a failed attempt unmet rules show in the error color.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final Color color = met
        ? palette.charging
        : strong
        ? Theme.of(context).colorScheme.error
        : palette.inkMuted;
    return Row(
      children: <Widget>[
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (Widget child, Animation<double> animation) =>
              ScaleTransition(scale: animation, child: child),
          child: DuotoneIcon(
            met ? RoadwayIcons.check : RoadwayIcons.info,
            key: ValueKey<bool>(met),
            size: 18,
            color: color,
            secondaryColor: met ? Colors.transparent : null,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: context.textTheme.bodyMedium!.copyWith(color: color),
        ),
      ],
    );
  }
}

class _NewPasswordField extends StatefulWidget {
  const _NewPasswordField({required this.onChanged, required this.onSubmitted});

  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  State<_NewPasswordField> createState() => _NewPasswordFieldState();
}

class _NewPasswordFieldState extends State<_NewPasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return RoadwayTextField(
      label: 'Contraseña',
      obscureText: !_visible,
      textInputAction: TextInputAction.done,
      autofillHints: const <String>[AutofillHints.newPassword],
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      trailing: IconButton(
        tooltip: _visible ? 'Ocultar contraseña' : 'Mostrar contraseña',
        icon: DuotoneIcon(
          _visible ? RoadwayIcons.eyeSlash : RoadwayIcons.eye,
          color: context.palette.inkMuted,
        ),
        onPressed: () => setState(() => _visible = !_visible),
      ),
    );
  }
}

class _VehicleStep extends StatelessWidget {
  const _VehicleStep({super.key});

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final RegisterCubit cubit = context.read<RegisterCubit>();
    final RegisterState state = context.watch<RegisterCubit>().state;
    final Vehicle draft = state.draft;
    final VehicleModelAsset? model = VehicleModels.of(draft);

    Future<void> finish({required bool save}) async {
      if (save) {
        await cubit.saveVehicle();
        if (cubit.state.failure != null) return;
      }
      if (context.mounted) context.go('/home');
    }

    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            children: <Widget>[
              Text(
                'Tu vehículo',
                style: text.headlineSmall!.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Con sus datos reales planeamos dónde tanquear y cuánto '
                'cuesta cada ruta.',
                style: text.bodyLarge!.copyWith(color: palette.inkMuted),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 210,
                child: VehicleModelView(
                  // A new model starts its own turn-in.
                  key: ValueKey<String>('${draft.make}|${draft.model}'),
                  paint: Color(state.paint.argb),
                  silhouette: VehicleSilhouettes.of(draft),
                  mesh: model == null ? null : VehicleModels.preview(model),
                  semanticLabel: state.vehicleComplete
                      ? '${draft.name} en ${state.paint.name.toLowerCase()}'
                      : 'Vista previa del vehículo',
                  initialYaw: 0.7,
                  pitch: 0.16,
                ),
              ),
              _PaintRow(selected: state.paint, onChosen: cubit.paintChosen),
              const SizedBox(height: 20),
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
              if (state.catalogDown) ...<Widget>[
                const SizedBox(height: 12),
                RoadwayTextField(
                  label: 'Marca',
                  textCapitalization: TextCapitalization.words,
                  onChanged: cubit.makeChosen,
                ),
                const SizedBox(height: 12),
                RoadwayTextField(
                  label: 'Modelo',
                  textCapitalization: TextCapitalization.words,
                  onChanged: cubit.modelChosen,
                ),
                const SizedBox(height: 10),
                Text(
                  'No pudimos cargar el catálogo; escribe la marca y el '
                  'modelo.',
                  style: text.bodySmall!.copyWith(color: palette.inkMuted),
                ),
              ] else ...<Widget>[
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
                          if (chosen != null) cubit.modelChosen(chosen);
                        },
                ),
              ],
              const SizedBox(height: 20),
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
              const SizedBox(height: 14),
              Text(
                state.specs?.efficiency == null
                    ? 'Consumo típico: ${Formatters.decimal(draft.efficiency)} '
                          '${draft.energy.efficiencyUnit}. Podrás ajustarlo '
                          'después.'
                    : 'Consumo del catálogo: '
                          '${Formatters.decimal(draft.efficiency)} '
                          '${draft.energy.efficiencyUnit}.',
                style: text.bodySmall!.copyWith(color: palette.inkMuted),
              ),
              if (state.failure != null) ...<Widget>[
                const SizedBox(height: 16),
                AuthFailureNote(state.failure!),
              ],
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            border: Border(top: BorderSide(color: palette.outline)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
            child: Row(
              children: <Widget>[
                TextButton(
                  onPressed: state.busy ? null : () => finish(save: false),
                  style: TextButton.styleFrom(foregroundColor: palette.ink),
                  child: Text(
                    'Después',
                    style: text.titleSmall!.copyWith(
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: PrimaryButton(
                    label: 'Guardar y empezar',
                    busy: state.busy,
                    onPressed: state.vehicleComplete
                        ? () => finish(save: true)
                        : null,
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

/// A row with a label, the chosen value and a chevron, opening a picker.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.value,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final String? value;
  final VoidCallback? onPressed;
  final bool loading;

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
          border: Border(bottom: BorderSide(color: palette.outline)),
        ),
        child: Row(
          children: <Widget>[
            Text(
              label,
              style: text.bodyLarge!.copyWith(
                color: enabled ? palette.ink : palette.inkMuted,
              ),
            ),
            const Spacer(),
            if (loading)
              SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: palette.inkMuted,
                ),
              )
            else
              Text(
                value ?? 'Elegir',
                style: text.bodyLarge!.copyWith(
                  color: value == null ? palette.inkMuted : palette.ink,
                  fontWeight: value == null ? FontWeight.w400 : FontWeight.w600,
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

class _PaintRow extends StatelessWidget {
  const _PaintRow({required this.selected, required this.onChosen});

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
            for (final PaintOption paint in RegisterCubit.paints)
              Pressable(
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
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.94,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.ink : palette.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? palette.ink : palette.outline),
        ),
        child: Text(
          label,
          style: context.textTheme.bodyMedium!.copyWith(
            color: selected ? palette.surface : palette.ink,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
