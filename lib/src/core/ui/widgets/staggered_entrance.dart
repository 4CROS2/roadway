import 'package:material_ui/material_ui.dart';

/// Rises and fades [child] in as [animation] runs, delayed by [index] so a
/// column of sections arrives one after another. At rest it is fully visible.
class StaggeredEntrance extends StatelessWidget {
  const StaggeredEntrance({
    super.key,
    required this.animation,
    required this.index,
    required this.child,
    this.step = 0.08,
    this.span = 0.5,
    this.offset = 28,
  });

  final Animation<double> animation;
  final int index;
  final Widget child;

  /// Fraction of the animation between consecutive items.
  final double step;

  /// Fraction of the animation one item takes.
  final double span;

  /// Logical pixels each item rises.
  final double offset;

  @override
  Widget build(BuildContext context) {
    final double start = (index * step).clamp(0.0, 1.0 - span);
    final Animation<double> t = CurvedAnimation(
      parent: animation,
      curve: Interval(start, start + span, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: t,
      child: child,
      builder: (BuildContext context, Widget? child) {
        return Opacity(
          opacity: t.value,
          child: Transform.translate(
            offset: Offset(0, (1 - t.value) * offset),
            child: child,
          ),
        );
      },
    );
  }
}
