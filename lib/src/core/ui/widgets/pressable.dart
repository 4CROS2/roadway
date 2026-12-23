import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/platform/haptics.dart';

/// Makes [child] respond to touch the way native cards do: it sinks while
/// held, springs back on release, and ticks once when tapped.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onPressed,
    this.onLongPress,
    this.pressedScale = 0.97,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  static const SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 520,
    damping: 32,
  );

  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  void _animateTo(double target) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _scale.value = target;
      return;
    }
    _scale.animateWith(
      SpringSimulation(_spring, _scale.value, target, _scale.velocity),
    );
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _animateTo(widget.pressedScale) : null,
        onTapUp: enabled ? (_) => _animateTo(1) : null,
        onTapCancel: enabled ? () => _animateTo(1) : null,
        onTap: enabled
            ? () {
                sl<Haptics>().selection();
                widget.onPressed!();
              }
            : null,
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                sl<Haptics>().impact();
                _animateTo(1);
                widget.onLongPress!();
              },
        child: AnimatedBuilder(
          animation: _scale,
          builder: (BuildContext context, Widget? child) =>
              Transform.scale(scale: _scale.value, child: child),
          child: widget.child,
        ),
      ),
    );
  }
}
