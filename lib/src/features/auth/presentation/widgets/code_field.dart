import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';

/// A one-time code shown as separate boxes over a single hidden text field,
/// so paste, autofill from the keyboard (iOS and Android SMS/mail codes) and
/// deleting all work like a normal field.
class CodeField extends StatefulWidget {
  const CodeField({
    super.key,
    required this.length,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final int length;
  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant CodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Semantics(
      label: 'Código de ${widget.length} dígitos',
      child: Stack(
        children: <Widget>[
          // The real field: invisible, but focused, autofilled and pasted into.
          Opacity(
            opacity: 0,
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              autofocus: true,
              enabled: widget.enabled,
              keyboardType: TextInputType.number,
              autofillHints: const <String>[AutofillHints.oneTimeCode],
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(widget.length),
              ],
              onChanged: widget.onChanged,
              showCursor: false,
              enableInteractiveSelection: false,
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _focus.requestFocus(),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < widget.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _Box(
                      digit: i < widget.value.length ? widget.value[i] : null,
                      active:
                          _focus.hasFocus &&
                          i == widget.value.length.clamp(0, widget.length - 1),
                      palette: palette,
                      style: text.headlineSmall!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.digit,
    required this.active,
    required this.palette,
    required this.style,
  });

  final String? digit;
  final bool active;
  final RoadwayPalette palette;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? palette.ink : palette.outline,
          width: active ? 1.6 : 1,
        ),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 140),
        transitionBuilder: (Widget child, Animation<double> animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Text(digit ?? '', key: ValueKey<String?>(digit), style: style),
      ),
    );
  }
}
