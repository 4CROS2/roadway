import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';

/// A surface lifted off the background by a two-layer soft shadow. When
/// [onTap] is set it presses in slightly, so it reads as touchable.
class RaisedPanel extends StatefulWidget {
  const RaisedPanel({
    super.key,
    required this.child,
    this.onTap,
    this.semanticLabel,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.color,
    this.elevation = 1,
    this.clip = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Defaults to the palette surface.
  final Color? color;
  final double elevation;

  /// Clips children to the rounded shape, for full-bleed images.
  final bool clip;

  @override
  State<RaisedPanel> createState() => _RaisedPanelState();
}

class _RaisedPanelState extends State<RaisedPanel> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final BorderRadius radius = BorderRadius.circular(widget.radius);
    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (widget.clip) {
      content = ClipRRect(borderRadius: radius, child: content);
    }

    Widget panel = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: widget.color ?? palette.surface,
        borderRadius: radius,
        boxShadow: palette.raised(
          _pressed ? widget.elevation * 0.5 : widget.elevation,
        ),
      ),
      child: content,
    );

    final VoidCallback? onTap = widget.onTap;
    if (onTap == null) return panel;

    panel = AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: panel,
    );
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: onTap,
        child: panel,
      ),
    );
  }
}
