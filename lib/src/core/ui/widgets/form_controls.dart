import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';

/// A labelled text field: hairline outline, ink outline on focus, error text
/// under it. Keeps the platform's text editing (selection, autofill, IME).
class RoadwayTextField extends StatelessWidget {
  const RoadwayTextField({
    super.key,
    required this.label,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscureText = false,
    this.trailing,
    this.enabled = true,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
  });

  final String label;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final Widget? trailing;
  final bool enabled;
  final bool autofocus;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      obscureText: obscureText,
      enabled: enabled,
      autofocus: autofocus,
      autocorrect: !obscureText && keyboardType != TextInputType.emailAddress,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      cursorColor: palette.ink,
      style: text.bodyLarge!.copyWith(color: palette.ink),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: text.bodyLarge!.copyWith(color: palette.inkMuted),
        floatingLabelStyle: text.bodyMedium!.copyWith(color: palette.ink),
        errorText: errorText,
        errorMaxLines: 2,
        filled: true,
        fillColor: enabled ? palette.surface : palette.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        suffixIcon: trailing,
        enabledBorder: border(palette.outline),
        disabledBorder: border(palette.outline),
        focusedBorder: border(palette.ink, 1.6),
        errorBorder: border(Theme.of(context).colorScheme.error),
        focusedErrorBorder: border(Theme.of(context).colorScheme.error, 1.6),
      ),
    );
  }
}

/// The screen's main action: full width, filled with the brand color, a
/// spinner in place of the label while [busy].
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final bool enabled = onPressed != null && !busy;
    return Pressable(
      onPressed: enabled ? onPressed : null,
      pressedScale: 0.98,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 54,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onPressed == null ? palette.outline : palette.routes,
          borderRadius: BorderRadius.circular(12),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: busy
              ? const SizedBox.square(
                  key: ValueKey<String>('busy'),
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Text(
                  label,
                  // Keyed by text: a new label crossfades in.
                  key: ValueKey<String>('label:$label'),
                  style: context.textTheme.titleSmall!.copyWith(
                    color: onPressed == null ? palette.inkMuted : Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }
}

/// A secondary, outlined action with a leading icon, such as signing in with
/// a provider. The label stays centred whatever the icon.
class OutlinedActionButton extends StatelessWidget {
  const OutlinedActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final Widget icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Pressable(
      onPressed: busy ? null : onPressed,
      pressedScale: 0.98,
      semanticLabel: label,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.ink.withValues(alpha: 0.75)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: busy
                  ? SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: palette.ink,
                      ),
                    )
                  : IconTheme(
                      data: IconThemeData(color: palette.ink, size: 22),
                      child: icon,
                    ),
            ),
            Text(
              label,
              style: context.textTheme.titleSmall!.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A thin rule with a word in the middle, between ways of doing the same.
class LabelledDivider extends StatelessWidget {
  const LabelledDivider(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Row(
      children: <Widget>[
        Expanded(child: Divider(color: palette.outline)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            label,
            style: context.textTheme.bodySmall!.copyWith(
              color: palette.inkMuted,
            ),
          ),
        ),
        Expanded(child: Divider(color: palette.outline)),
      ],
    );
  }
}
