part of '../roadway_icons.dart';

/// A [DuotoneIcon] that animates in and out of a selected state, for tab
/// bars, toggles and chips.
///
/// Selecting it pours the fill in (it grows from the centre into its
/// outline), tints both layers with the selected colors and gives the icon a
/// short pop. Deselecting drains the fill and fades the colors back, with no
/// pop. With [MediaQueryData.disableAnimations] it changes at once.
///
/// ```dart
/// AnimatedDuotoneIcon(
///   RoadwayIcons.house,
///   selected: index == 0,
///   color: muted,
///   selectedColor: accent,
///   selectedSecondaryColor: accent.withValues(alpha: 0.35),
/// )
/// ```
class AnimatedDuotoneIcon extends StatefulWidget {
  /// Creates an animated duotone icon.
  const AnimatedDuotoneIcon(
    this.icon, {
    super.key,
    required this.selected,
    this.size,
    this.color,
    this.selectedColor,
    this.secondaryColor,
    this.selectedSecondaryColor,
    this.duration = const Duration(milliseconds: 420),
    this.semanticLabel,
  });

  /// The icon to draw.
  final DuotoneIconData? icon;

  /// Whether the icon shows its selected state.
  final bool selected;

  /// Icon size in logical pixels. Defaults to the [IconTheme] size.
  final double? size;

  /// Outline color at rest. Defaults to the [IconTheme] color.
  final Color? color;

  /// Outline color when selected. Defaults to [color].
  final Color? selectedColor;

  /// Fill color at rest. Defaults to [color] at
  /// [kDuotoneSecondaryOpacity] of its alpha.
  final Color? secondaryColor;

  /// Fill color when selected. Defaults to [selectedColor] at
  /// [kDuotoneSecondaryOpacity] of its alpha.
  final Color? selectedSecondaryColor;

  /// Length of the selection animation; deselecting takes about half.
  final Duration duration;

  /// Accessibility label announced by screen readers.
  final String? semanticLabel;

  @override
  State<AnimatedDuotoneIcon> createState() => _AnimatedDuotoneIconState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<DuotoneIconData>('icon', icon))
      ..add(FlagProperty('selected', value: selected, ifTrue: 'selected'))
      ..add(DoubleProperty('size', size, defaultValue: null));
  }
}

class _AnimatedDuotoneIconState extends State<AnimatedDuotoneIcon>
    with TickerProviderStateMixin {
  /// 0 at rest, 1 selected: drives colors and the fill.
  late final AnimationController _selection = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: widget.duration ~/ 2,
    value: widget.selected ? 1 : 0,
  );

  /// One-shot pop played when the icon becomes selected.
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  /// The fill grows from 45 % with a slight overshoot, as if poured in.
  late final Animation<double> _fill = Tween<double>(begin: 0.45, end: 1)
      .animate(
        CurvedAnimation(
          parent: _selection,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        ),
      );

  late final Animation<double> _tint = CurvedAnimation(
    parent: _selection,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  /// Up quickly, settle back with a small bounce.
  late final Animation<double> _scale = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1,
          end: 1.18,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 35,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.18,
          end: 1,
        ).chain(CurveTween(curve: Curves.elasticOut)),
        weight: 65,
      ),
    ],
  ).animate(_pop);

  @override
  void didUpdateWidget(covariant AnimatedDuotoneIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    _selection
      ..duration = widget.duration
      ..reverseDuration = widget.duration ~/ 2;
    _pop.duration = widget.duration;
    if (widget.selected == oldWidget.selected) return;
    final bool still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _selection.value = widget.selected ? 1 : 0;
      return;
    }
    if (widget.selected) {
      _selection.forward();
      _pop.forward(from: 0);
    } else {
      _selection.reverse();
    }
  }

  @override
  void dispose() {
    _selection.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final IconThemeData theme = IconTheme.of(context);
    final double size = widget.size ?? theme.size ?? 24.0;
    final DuotoneIconData? icon = widget.icon;
    if (icon == null) {
      return Semantics(
        label: widget.semanticLabel,
        child: SizedBox(width: size, height: size),
      );
    }
    final Color rest = widget.color ?? theme.color ?? const Color(0xFF000000);
    final Color selected = widget.selectedColor ?? rest;
    Color shade(Color c) => c.withValues(alpha: c.a * kDuotoneSecondaryOpacity);
    final Color restFill = widget.secondaryColor ?? shade(rest);
    final Color selectedFill = widget.selectedSecondaryColor ?? shade(selected);

    return Semantics(
      label: widget.semanticLabel,
      selected: widget.selected,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[_selection, _pop]),
          builder: (BuildContext context, Widget? _) {
            final double t = _tint.value;
            return Transform.scale(
              scale: _scale.value,
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Transform.scale(
                      // At rest the fill keeps its full size, only its color
                      // changes; selecting re-pours it from the centre.
                      scale: _selection.isAnimating ? _fill.value : 1,
                      child: Icon(
                        icon.secondary,
                        size: size,
                        color: Color.lerp(restFill, selectedFill, t),
                      ),
                    ),
                    Icon(
                      icon.primary,
                      size: size,
                      color: Color.lerp(rest, selected, t),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
