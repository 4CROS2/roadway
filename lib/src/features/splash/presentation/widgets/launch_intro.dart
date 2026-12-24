import 'dart:ui' as ui;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/constants/constants.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/splash/presentation/cubit/intro_cubit.dart';
import 'package:roadway/src/features/splash/presentation/widgets/roadway_mark.dart';

/// Plays the launch animation over the app once, on the same plain ground
/// as the system launch screen: the map unfolds, the route is drawn from
/// its start to the flag, "ROADWAY" comes in letter by letter, and the
/// whole leaves toward the first screen. The app loads underneath.
class LaunchIntro extends StatelessWidget {
  const LaunchIntro({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<IntroCubit>(
      create: (_) {
        final SessionCubit session = sl<SessionCubit>();
        bool known(SessionState state) => state is! SessionChecking;
        return IntroCubit(
          appReady: known(session.state),
          readiness: session.stream.map(known),
        );
      },
      child: Stack(
        children: <Widget>[
          child,
          Builder(
            builder: (BuildContext context) {
              final bool showing = context.select(
                (IntroCubit cubit) => cubit.state.status != IntroStatus.done,
              );
              return showing ? const _IntroOverlay() : const SizedBox.shrink();
            },
          ),
        ],
      ),
    );
  }
}

class _IntroOverlay extends StatefulWidget {
  const _IntroOverlay();

  @override
  State<_IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends State<_IntroOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _build = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final IntroCubit cubit = context.read<IntroCubit>();
    if (MediaQuery.disableAnimationsOf(context)) {
      // Reduced motion: the finished mark, held briefly, then a fade.
      _build.value = 1;
      _exit.duration = const Duration(milliseconds: 250);
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        if (mounted) cubit.played();
      });
    } else {
      _build.forward().whenComplete(() {
        if (mounted) cubit.played();
      });
    }
  }

  @override
  void dispose() {
    _build.dispose();
    _exit.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    await _exit.forward();
    if (mounted) context.read<IntroCubit>().left();
  }

  @override
  Widget build(BuildContext context) {
    final bool dark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final Color ground = dark
        ? RoadwayMarkColors.night
        : RoadwayMarkColors.paper;
    final Color ink = dark ? Colors.white : const Color(0xFF0B1A3D);
    return BlocListener<IntroCubit, IntroState>(
      listenWhen: (IntroState before, IntroState now) =>
          before.status != now.status && now.status == IntroStatus.leaving,
      listener: (_, _) => _leave(),
      // Blocks touches until it has gone; screen readers hear the name.
      child: AbsorbPointer(
        child: Semantics(
          label: 'Roadway',
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: Listenable.merge(<Listenable>[_build, _exit]),
              builder: (BuildContext context, _) {
                final double t = _build.value;
                final double out = Curves.easeInCubic.transform(_exit.value);
                double phase(double from, double to) =>
                    ((t - from) / (to - from)).clamp(0.0, 1.0);
                return Opacity(
                  opacity:
                      1 -
                      Curves.easeIn.transform(
                        ((_exit.value - 0.25) / 0.75).clamp(0.0, 1.0),
                      ),
                  child: ColoredBox(
                    color: ground,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Transform.scale(
                            scale: 1 + 0.18 * out,
                            child: SizedBox.square(
                              dimension: 176,
                              child: CustomPaint(
                                painter: RoadwayMarkPainter(
                                  frame: RoadwayMarkFrame(
                                    unfold: phase(0, 0.4),
                                    start: phase(0.32, 0.55),
                                    route: phase(0.42, 0.78),
                                    flag: phase(0.7, 0.9),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Opacity(
                            opacity: 1 - (out * 2).clamp(0.0, 1.0),
                            child: _Wordmark(
                              progress: phase(0.62, 1),
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// "ROADWAY", each letter rising into place a moment after the one before.
class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.progress, required this.color});

  static const String word = 'ROADWAY';

  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = TextStyle(
      fontFamily: AppConstants.primaryFont,
      fontSize: 26,
      fontWeight: FontWeight.w600,
      letterSpacing: 7,
      color: color,
      height: 1,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < word.length; i++)
          Builder(
            builder: (BuildContext context) {
              const double stagger = 0.07;
              final double local =
                  ((progress - i * stagger) / (1 - (word.length - 1) * stagger))
                      .clamp(0.0, 1.0);
              final double eased = Curves.easeOutCubic.transform(local);
              return Opacity(
                opacity: eased,
                child: Transform.translate(
                  offset: Offset(0, ui.lerpDouble(14, 0, eased)!),
                  child: Text(word[i], style: style),
                ),
              );
            },
          ),
      ],
    );
  }
}
