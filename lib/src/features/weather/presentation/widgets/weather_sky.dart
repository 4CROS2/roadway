import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/shaders/shader_surface.dart';
import 'package:roadway/src/features/weather/domain/entity/sky_scene.dart';
import 'package:roadway/src/features/weather/presentation/cubit/weather_cubit.dart';

/// Where the sky's pieces sit inside the box it paints, in logical px.
@immutable
final class SkyLayout {
  const SkyLayout({
    required this.fadeFrom,
    required this.fadeTo,
    required this.orbTop,
    this.orbRight = 36,
    this.orbRadius = 12,
  });

  /// From this y the sky starts melting into the background...
  final double fadeFrom;

  /// ...and from this one it is only background.
  final double fadeTo;

  /// Center of the sun or moon: from the top, and from the right edge.
  final double orbTop;
  final double orbRight;
  final double orbRadius;

  @override
  bool operator ==(Object other) =>
      other is SkyLayout &&
      other.fadeFrom == fadeFrom &&
      other.fadeTo == fadeTo &&
      other.orbTop == orbTop &&
      other.orbRight == orbRight &&
      other.orbRadius == orbRadius;

  @override
  int get hashCode =>
      Object.hash(fadeFrom, fadeTo, orbTop, orbRight, orbRadius);
}

/// The live sky where the traveller is, from [WeatherCubit]: the animated
/// [WeatherSky] behind [child], and the status bar icons in a color that
/// reads over it. Without a [cubit] the sky follows the clock alone.
class LiveWeatherSky extends StatelessWidget {
  const LiveWeatherSky({
    super.key,
    required this.cubit,
    required this.layout,
    required this.child,
  });

  final WeatherCubit? cubit;
  final SkyLayout layout;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final WeatherCubit? cubit = this.cubit;
    if (cubit == null) {
      return _withOverlay(SkyScene.at(now: DateTime.now()));
    }
    return BlocProvider<WeatherCubit>.value(
      value: cubit,
      child: Builder(
        builder: (BuildContext context) {
          // Rebuilds only when these change.
          context.select((WeatherCubit cubit) => cubit.state.scene);
          final WeatherState state = context.read<WeatherCubit>().state;
          return _withOverlay(state.scene);
        },
      ),
    );
  }

  Widget _withOverlay(SkyScene scene) {
    final SystemUiOverlayStyle overlay = scene.darkSky
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay.copyWith(statusBarColor: Colors.transparent),
      child: WeatherSky(scene: scene, layout: layout, child: child),
    );
  }
}

/// One compact line over the sky: the temperature and what the sky is doing
/// (with the moon phase on clear nights). Empty until the first report.
class WeatherSkyLine extends StatelessWidget {
  const WeatherSkyLine({super.key, required this.cubit});

  final WeatherCubit? cubit;

  @override
  Widget build(BuildContext context) {
    final WeatherCubit? cubit = this.cubit;
    if (cubit == null) return const SizedBox.shrink();
    return BlocProvider<WeatherCubit>.value(
      value: cubit,
      child: Builder(
        builder: (BuildContext context) {
          final WeatherState state = context.watch<WeatherCubit>().state;

          final String? temperature = state.temperature;
          final String? summary = state.summary;
          final bool light = state.scene.darkSky;
          final Color ink = light ? Colors.white : const Color(0xFF1A1D23);
          final List<Shadow> shadows = <Shadow>[
            Shadow(
              color: (light ? Colors.black : Colors.white).withValues(
                alpha: light ? 0.35 : 0.45,
              ),
              blurRadius: 6,
            ),
          ];
          final TextTheme text = context.textTheme;
          final Widget line = temperature == null && summary == null
              ? const SizedBox.shrink(key: ValueKey<String>('empty'))
              : Semantics(
                  key: ValueKey<String>('$temperature $summary $light'),
                  label: <String?>[
                    temperature,
                    summary,
                  ].whereType<String>().join(', '),
                  excludeSemantics: true,
                  child: Row(
                    children: <Widget>[
                      if (temperature != null)
                        Text(
                          temperature,
                          style: text.titleMedium!.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w700,
                            height: 1,
                            shadows: shadows,
                          ),
                        ),
                      if (temperature != null && summary != null)
                        const SizedBox(width: 8),
                      if (summary != null)
                        Flexible(
                          child: Text(
                            summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium!.copyWith(
                              color: ink.withValues(alpha: 0.9),
                              fontWeight: FontWeight.w500,
                              height: 1,
                              shadows: shadows,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[...previous, ?current],
            ),
            child: line,
          );
        },
      ),
    );
  }
}

/// The sky of [scene], animated by `shaders/sky.frag`: gradient, sun or moon
/// in its phase, stars, clouds, rain, snow, fog, lightning and frost. Changes
/// in the scene ease in over about a second; it stands still when the system
/// asks for no animations and pauses where tickers are muted (hidden tabs).
class WeatherSky extends StatefulWidget {
  const WeatherSky({
    super.key,
    required this.scene,
    required this.layout,
    this.child,
  });

  final SkyScene scene;
  final SkyLayout layout;
  final Widget? child;

  @override
  State<WeatherSky> createState() => _WeatherSkyState();
}

class _WeatherSkyState extends State<WeatherSky>
    with SingleTickerProviderStateMixin {
  final _SkyClock _clock = _SkyClock();
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _clock.jumpTo(widget.scene);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _ticker.stop();
      _clock
        ..time = _SkyClock.stillTime
        ..jumpTo(widget.scene);
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(covariant WeatherSky oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_still && oldWidget.scene != widget.scene) {
      _clock.jumpTo(widget.scene);
    }
  }

  void _onTick(Duration elapsed) {
    final double dt = math.min(
      (elapsed - _last).inMicroseconds / Duration.microsecondsPerSecond,
      0.1,
    );
    _last = elapsed;
    _clock.advance(dt, widget.scene);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return ShaderSurface<_SkyUniforms>(
      shader: AppShader.sky,
      repaint: _clock,
      uniforms: _SkyUniforms(
        clock: _clock,
        base: palette.background,
        layout: widget.layout,
      ),
      placeholder: _FlatSky(
        scene: widget.scene,
        base: palette.background,
        layout: widget.layout,
      ),
      child: widget.child,
    );
  }
}

/// The animated values the shader reads each frame: time, and the scene
/// eased towards its latest target.
final class _SkyClock extends ChangeNotifier {
  /// A frame with stars and clouds in good places, for still mode.
  static const double stillTime = 12;

  /// Seconds for a change in the weather to get most of the way there.
  static const double _ease = 0.9;

  double time = 0;
  double daylight = 0;
  double cloud = 0;
  double rain = 0;
  double snow = 0;
  double fog = 0;
  double storm = 0;
  double cold = 0;
  double stars = 0;
  double orbs = 0;
  double moonAge = 0;
  double southern = 0;

  void jumpTo(SkyScene scene) {
    _approach(scene, 1);
    notifyListeners();
  }

  void advance(double seconds, SkyScene scene) {
    // Wraps after an hour, so the float keeps its precision on the GPU.
    time = (time + seconds) % 3600;
    _approach(scene, 1 - math.exp(-seconds / _ease));
    notifyListeners();
  }

  void _approach(SkyScene scene, double t) {
    double to(double from, double target) => from + (target - from) * t;
    daylight = to(daylight, scene.daylight);
    cloud = to(cloud, scene.cloudCover);
    rain = to(rain, scene.rain);
    snow = to(snow, scene.snow);
    fog = to(fog, scene.fog);
    storm = to(storm, scene.storm);
    cold = to(cold, scene.cold);
    stars = to(stars, scene.starVisibility);
    orbs = to(orbs, scene.orbVisibility);
    // The moon moves too slowly to need easing (and wraps at new moon).
    moonAge = scene.moonAge;
    southern = scene.southern ? 1 : 0;
  }
}

/// Uniforms of `shaders/sky.frag`, in declaration order.
final class _SkyUniforms implements ShaderUniforms {
  const _SkyUniforms({
    required this.clock,
    required this.base,
    required this.layout,
  });

  final _SkyClock clock;
  final Color base;
  final SkyLayout layout;

  @override
  void write(UniformWriter writer, Size size) {
    writer
      ..size(size)
      ..float(clock.time)
      ..float(clock.daylight)
      ..float(clock.cloud)
      ..float(clock.rain)
      ..float(clock.snow)
      ..float(clock.fog)
      ..float(clock.storm)
      ..float(clock.cold)
      ..float(clock.moonAge)
      ..float(clock.southern)
      ..float(clock.stars)
      ..float(clock.orbs)
      ..color(base)
      ..vec2(layout.fadeFrom, layout.fadeTo)
      ..vec2(size.width - layout.orbRight, layout.orbTop)
      ..float(layout.orbRadius);
  }

  @override
  bool operator ==(Object other) =>
      other is _SkyUniforms &&
      identical(other.clock, clock) &&
      other.base == base &&
      other.layout == layout;

  @override
  int get hashCode => Object.hash(clock, base, layout);
}

/// A still gradient of the same sky, while the shader loads or where it
/// cannot (tests, unsupported backends).
class _FlatSky extends StatelessWidget {
  const _FlatSky({
    required this.scene,
    required this.base,
    required this.layout,
  });

  final SkyScene scene;
  final Color base;
  final SkyLayout layout;

  static const Color _night = Color(0xFF0A1433);
  static const Color _day = Color(0xFF3A7BE0);
  static const Color _overcastNight = Color(0xFF2A2E3A);
  static const Color _overcastDay = Color(0xFFB9C0CB);

  @override
  Widget build(BuildContext context) {
    final double cover = scene.cloudCover * 0.8;
    final Color top = Color.lerp(
      Color.lerp(_night, _day, scene.daylight),
      Color.lerp(_overcastNight, _overcastDay, scene.daylight),
      cover,
    )!;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double height = constraints.maxHeight;
        if (!height.isFinite || height <= 0) return const SizedBox.expand();
        final double from = (layout.fadeFrom / height).clamp(0.0, 1.0);
        final double to = (layout.fadeTo / height).clamp(from, 1.0);
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[top, top, base, base],
              stops: <double>[0, from, to, 1],
            ),
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}
