import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';

/// Evenly spread [T] shortcuts: each a tinted tile with its colored glyph over
/// a label. Tiles are at least 48 pt and press in when touched.
class QuickActionRow<T> extends StatelessWidget {
  const QuickActionRow({
    super.key,
    required this.items,
    required this.label,
    required this.glyph,
    required this.color,
    required this.onSelected,
  });

  final List<T> items;
  final String Function(T item) label;
  final AppGlyph Function(T item) glyph;
  final Color Function(T item) color;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final T item in items)
          Expanded(
            child: _QuickAction(
              label: label(item),
              glyph: glyph(item),
              color: color(item),
              onTap: () => onSelected(item),
            ),
          ),
      ],
    );
  }
}

class _QuickAction extends StatefulWidget {
  const _QuickAction({
    required this.label,
    required this.glyph,
    required this.color,
    required this.onTap,
  });

  final String label;
  final AppGlyph glyph;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_QuickAction> createState() => _QuickActionState();
}

class _QuickActionState extends State<_QuickAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: Column(
          children: <Widget>[
            AnimatedScale(
              scale: _pressed ? 0.9 : 1,
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutCubic,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      widget.color.withValues(alpha: 0.10),
                      widget.color.withValues(alpha: 0.22),
                    ],
                  ),
                  border: Border.all(
                    color: widget.color.withValues(alpha: 0.18),
                  ),
                ),
                child: AppGlyphIcon(
                  widget.glyph,
                  size: 26,
                  color: widget.color,
                ),
              ),
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                style: context.textTheme.labelSmall!.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
