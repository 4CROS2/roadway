import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';

/// Español or English, side by side like the theme choices, the current one
/// outlined in the accent.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key});

  static const Map<String, ({String label, String short})> _languages =
      <String, ({String label, String short})>{
        'es': (label: 'Español', short: 'ES'),
        'en': (label: 'English', short: 'EN'),
      };

  @override
  Widget build(BuildContext context) {
    final String selected = context.select<AppCubit, String>(
      (AppCubit cubit) => cubit.state.locale.languageCode,
    );
    return Semantics(
      label: 'Idioma',
      container: true,
      child: Row(
        children: <Widget>[
          for (final MapEntry<String, ({String label, String short})> language
              in _languages.entries) ...<Widget>[
            if (language.key != _languages.keys.first)
              const SizedBox(width: 10),
            Expanded(
              child: _Choice(
                label: language.value.label,
                short: language.value.short,
                selected: language.key == selected,
                onPressed: () =>
                    context.read<AppCubit>().changeLanguage(language.key),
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
    required this.label,
    required this.short,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final String short;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Color tone = selected ? palette.routes : palette.inkMuted;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onPressed: onPressed,
        pressedScale: 0.96,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  short,
                  style: text.labelLarge!.copyWith(
                    color: selected ? palette.routes : palette.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: text.labelLarge!.copyWith(
                    color: selected ? palette.routes : palette.ink,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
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
