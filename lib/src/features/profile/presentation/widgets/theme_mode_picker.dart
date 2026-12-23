import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';
import 'package:roadway_icons/roadway_icons.dart';

extension on ThemeMode {
  String get label => switch (this) {
    ThemeMode.system => 'Automático',
    ThemeMode.light => 'Claro',
    ThemeMode.dark => 'Oscuro',
  };

  DuotoneIconData get icon => switch (this) {
    ThemeMode.system => RoadwayIcons.circleHalf,
    ThemeMode.light => RoadwayIcons.sun,
    ThemeMode.dark => RoadwayIcons.moon,
  };
}

/// Light, dark or following the phone: three side-by-side choices, the
/// current one outlined in the accent.
class ThemeModePicker extends StatelessWidget {
  const ThemeModePicker({super.key});

  static const List<ThemeMode> _order = <ThemeMode>[
    ThemeMode.light,
    ThemeMode.dark,
    ThemeMode.system,
  ];

  @override
  Widget build(BuildContext context) {
    final ThemeMode selected = context.select<AppCubit, ThemeMode>(
      (AppCubit cubit) => cubit.state.themeMode,
    );
    return Semantics(
      label: 'Apariencia',
      container: true,
      child: Row(
        children: <Widget>[
          for (final ThemeMode mode in _order) ...<Widget>[
            if (mode != _order.first) const SizedBox(width: 10),
            Expanded(
              child: _Choice(
                mode: mode,
                selected: mode == selected,
                onPressed: () => context.read<AppCubit>().changeThemeMode(mode),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.mode,
    required this.selected,
    required this.onPressed,
  });

  final ThemeMode mode;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onPressed: onPressed,
        pressedScale: 0.96,
        semanticLabel: mode.label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: selected
                ? palette.routes.withValues(alpha: 0.10)
                : palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? palette.routes : palette.outline,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: <Widget>[
              DuotoneIcon(
                mode.icon,
                size: 26,
                color: selected ? palette.routes : palette.ink,
                secondaryColor: (selected ? palette.routes : palette.inkMuted)
                    .withValues(alpha: 0.3),
              ),
              const SizedBox(height: 8),
              Text(
                mode.label,
                style: context.textTheme.labelLarge!.copyWith(
                  color: selected ? palette.routes : palette.ink,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
