import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A horizontally snapping run of [T] cards. Cards away from the centre shrink
/// and dim a little, so the one in focus reads as the current one.
class SnapCarousel<T> extends StatefulWidget {
  const SnapCarousel({
    super.key,
    required this.items,
    required this.itemBuilder,
    required this.height,
    this.viewportFraction = 0.82,
    this.gap = 12,
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final double height;
  final double viewportFraction;
  final double gap;

  @override
  State<SnapCarousel<T>> createState() => _SnapCarouselState<T>();
}

class _SnapCarouselState<T> extends State<SnapCarousel<T>> {
  late final PageController _controller = PageController(
    viewportFraction: widget.viewportFraction,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: PageView.builder(
        controller: _controller,
        padEnds: false,
        clipBehavior: Clip.none,
        itemCount: widget.items.length,
        itemBuilder: (BuildContext context, int index) {
          return AnimatedBuilder(
            animation: _controller,
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: widget.gap),
              child: widget.itemBuilder(context, widget.items[index]),
            ),
            builder: (BuildContext context, Widget? child) {
              final double page =
                  _controller.hasClients && _controller.position.haveDimensions
                  ? _controller.page ?? 0
                  : 0;
              final double distance = math.min((page - index).abs(), 1);
              return Opacity(
                opacity: 1 - distance * 0.25,
                child: Transform.scale(
                  scale: 1 - distance * 0.06,
                  alignment: AlignmentDirectional.centerStart,
                  child: child,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
