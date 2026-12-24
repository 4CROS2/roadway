import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/platform/haptics.dart';
import 'package:roadway/src/core/theme/map_colors.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/map/drive_map.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart' show MapModel;
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/drive/presentation/cubit/drive_cubit.dart';
import 'package:roadway/src/features/drive/presentation/model/drive_scene_builder.dart';
import 'package:roadway/src/features/drive/presentation/widgets/drive_banner.dart';
import 'package:roadway/src/features/drive/presentation/widgets/driving_panel.dart';
import 'package:roadway/src/features/drive/presentation/widgets/report_sheet.dart';
import 'package:roadway/src/features/drive/presentation/widgets/start_panel.dart';
import 'package:roadway/src/features/weather/presentation/cubit/weather_cubit.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_model_files.dart';
import 'package:roadway_icons/roadway_icons.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// The trip on a full-screen 3D map: first the route and the button to leave,
/// then the live drive with its alerts, and the arrival.
class DrivePage extends StatefulWidget {
  const DrivePage({super.key});

  @override
  State<DrivePage> createState() => _DrivePageState();
}

class _DrivePageState extends State<DrivePage> {
  final DriveCubit _drive = sl<DriveCubit>();
  final WeatherCubit _weather = sl<WeatherCubit>();
  late final ValueNotifier<DrivePose?> _pose = ValueNotifier<DrivePose?>(
    _drive.state.pose,
  );

  @override
  void dispose() {
    _drive.stop();
    unawaited(_keepAwake(false));
    _pose.dispose();
    super.dispose();
  }

  Future<void> _keepAwake(bool awake) async {
    try {
      await WakelockPlus.toggle(enable: awake);
    } on Object catch (error) {
      debugPrint('DrivePage: could not change the wakelock: $error');
    }
  }

  Future<void> _report() async {
    final RoadSignKind? kind = await ReportSheet.show(context);
    if (kind != null) unawaited(_drive.report(kind));
  }

  Future<void> _leave() async {
    if (_drive.state.status == DriveStatus.driving) {
      final bool? confirmed = await showAdaptiveDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog.adaptive(
          title: const Text('¿Terminar el viaje?'),
          content: const Text('Dejaremos de guiarte hacia tu destino.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Seguir en ruta'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Terminar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    context.canPop() ? context.pop() : context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<DriveCubit>.value(value: _drive),
        BlocProvider<WeatherCubit>.value(value: _weather),
      ],
      child: MultiBlocListener(
        listeners: <BlocListener<DriveCubit, DriveState>>[
          BlocListener<DriveCubit, DriveState>(
            listenWhen: (DriveState a, DriveState b) => a.pose != b.pose,
            listener: (_, DriveState state) => _pose.value = state.pose,
          ),
          BlocListener<DriveCubit, DriveState>(
            listenWhen: (DriveState a, DriveState b) => a.status != b.status,
            listener: (_, DriveState state) =>
                unawaited(_keepAwake(state.status == DriveStatus.driving)),
          ),
          BlocListener<DriveCubit, DriveState>(
            listenWhen: (DriveState a, DriveState b) =>
                b.alert != null && a.alert?.id != b.alert!.id,
            listener: (_, _) => sl<Haptics>().impact(),
          ),
          BlocListener<DriveCubit, DriveState>(
            listenWhen: (DriveState a, DriveState b) =>
                b.message != null && a.message != b.message,
            listener: (BuildContext context, DriveState state) =>
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(state.message!))),
          ),
        ],
        child: Builder(
          builder: (BuildContext context) => PopScope(
            canPop: context.select(
              (DriveCubit cubit) => cubit.state.status != DriveStatus.driving,
            ),
            onPopInvokedWithResult: (bool popped, _) {
              if (!popped) unawaited(_leave());
            },
            child: Scaffold(
              backgroundColor: context.palette.background,
              body: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  _Map(pose: _pose),
                  _Overlay(onReport: _report, onLeave: _leave),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The map, rebuilt only when what it draws changes; the pose reaches it on
/// its own.
class _Map extends StatelessWidget {
  const _Map({required this.pose});

  final ValueNotifier<DrivePose?> pose;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final MapColors map = context.mapColors;
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final WeatherState weather = context.watch<WeatherCubit>().state;
    final DriveCubit drive = context.read<DriveCubit>();
    context.select(
      (DriveCubit cubit) => (
        cubit.state.route,
        cubit.state.reports,
        cubit.state.cameras,
        cubit.state.status,
        cubit.state.mode,
        cubit.state.following,
        cubit.state.gyroscope,
      ),
    );
    final DriveState state = drive.state;
    if (state.route == null) return const SizedBox.expand();
    final bool ready = state.status == DriveStatus.ready;
    return DriveMap(
      scene: DriveSceneBuilder.build(
        route: state.route!,
        reports: state.reports,
        cameras: state.cameras,
        weather: weather.weather,
      ),
      pose: pose,
      colors: DriveMapColors(
        route: map.route,
        casing: palette.surface,
        moderate: map.moderateTraffic,
        heavy: map.heavyTraffic,
        severe: map.severeTraffic,
        label: palette.ink,
        labelHalo: palette.surface,
        sky: map.sky,
        skyHigh: map.skyHigh,
        space: map.space,
      ),
      vehicleModel: switch (state.request?.vehicle) {
        final vehicle? => MapModel(
          uri: VehicleModelFiles.uriFor(vehicle),
          position: state.route!.path.first,
          scale: 2.4,
        ),
        null => null,
      },
      mode: state.mode,
      following: state.following,
      gyroscope: state.gyroscope,
      overview: ready,
      padding: _isWide(context)
          ? EdgeInsets.fromLTRB(
              safe.left + _panelWidth + 24,
              safe.top + 16,
              safe.right + 80,
              safe.bottom + 16,
            )
          : EdgeInsets.fromLTRB(
              16,
              safe.top + 72,
              16,
              safe.bottom + (ready ? 340 : 150),
            ),
      onPanned: drive.panned,
    );
  }
}

class _Overlay extends StatelessWidget {
  const _Overlay({required this.onReport, required this.onLeave});

  final VoidCallback onReport;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final DriveCubit cubit = context.read<DriveCubit>();
    final DriveState state = context.watch<DriveCubit>().state;
    final bool driving = state.status == DriveStatus.driving;
    final Widget panel = switch (state.status) {
      DriveStatus.idle => const SizedBox.shrink(),
      DriveStatus.ready => StartPanel(
        state: state,
        now: DateTime.now(),
        onStart: cubit.start,
      ),
      DriveStatus.driving => DrivingPanel(state: state, onStop: onLeave),
      DriveStatus.arrived => ArrivedPanel(
        destination: state.request!.destination.name,
        onDone: onLeave,
      ),
    };
    final Widget controls = _Controls(state: state, onReport: onReport);
    final bool wide = _isWide(context);
    return SafeArea(
      minimum: const EdgeInsets.all(12),
      child: Stack(
        children: <Widget>[
          if (wide && driving)
            Align(alignment: AlignmentDirectional.bottomEnd, child: controls),
          Align(
            alignment: wide
                ? AlignmentDirectional.bottomStart
                : Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? _panelWidth : 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _Banner(state: state, onLeave: onLeave),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      // Large text on a small screen still fits.
                      child: SingleChildScrollView(
                        reverse: true,
                        clipBehavior: Clip.none,
                        // The map gets the touches between the controls.
                        hitTestBehavior: HitTestBehavior.deferToChild,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (driving && !wide) ...<Widget>[
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: controls,
                              ),
                              const SizedBox(height: 12),
                            ],
                            panel,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Width of the panel when it stands beside the map's focus.
const double _panelWidth = 400;

/// On a wide screen the panel goes to a side, leaving the road in view.
bool _isWide(BuildContext context) {
  final Size size = MediaQuery.sizeOf(context);
  return size.width > size.height && size.width >= 640;
}

/// The top of the screen: the alert ahead first, then a question about what
/// was just passed.
class _Banner extends StatelessWidget {
  const _Banner({required this.state, required this.onLeave});

  final DriveState state;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: switch (state) {
        DriveState(status: DriveStatus.driving, :final alert?) => AlertBanner(
          alert,
          key: ValueKey<String>('alert-${alert.id}'),
        ),
        DriveState(status: DriveStatus.driving, :final toVerify?) =>
          VerifyBanner(
            key: ValueKey<String>('verify-${toVerify.id}'),
            report: toVerify,
            onAnswer: (bool present) =>
                context.read<DriveCubit>().verify(present: present),
          ),
        DriveState(status: DriveStatus.driving) => const SizedBox(
          width: double.infinity,
        ),
        _ => Align(
          alignment: AlignmentDirectional.centerStart,
          child: _RoundButton(
            icon: RoadwayIcons.arrowLeft,
            label: 'Volver',
            onPressed: onLeave,
          ),
        ),
      },
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.state, required this.onReport});

  final DriveState state;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final DriveCubit cubit = context.read<DriveCubit>();
    final bool horizon = state.mode == DriveCameraMode.horizon;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!state.following) ...<Widget>[
          _RoundButton(
            icon: RoadwayIcons.navigationArrow,
            label: 'Volver a mi vehículo',
            active: true,
            onPressed: cubit.recenter,
          ),
          const SizedBox(height: 10),
        ],
        _RoundButton(
          icon: horizon ? RoadwayIcons.map : RoadwayIcons.mountains,
          label: horizon ? 'Ver desde arriba' : 'Ver hacia el horizonte',
          onPressed: cubit.toggleMode,
        ),
        const SizedBox(height: 10),
        _RoundButton(
          icon: RoadwayIcons.compass,
          label: state.gyroscope
              ? 'Dejar de mover el mapa con el dispositivo'
              : 'Mover el mapa con el dispositivo',
          active: state.gyroscope,
          onPressed: cubit.toggleGyroscope,
        ),
        const SizedBox(height: 10),
        _RoundButton(
          icon: RoadwayIcons.plus,
          label: 'Reportar una novedad',
          size: 60,
          tone: context.palette.fuel,
          active: true,
          onPressed: state.reportStatus.isLoading ? null : onReport,
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
    this.size = 52,
    this.tone,
  });

  final DuotoneIconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool active;
  final double size;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.9,
      semanticLabel: label,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? tone ?? palette.routes : palette.surface,
          shape: BoxShape.circle,
          boxShadow: palette.raised(0.8),
        ),
        child: DuotoneIcon(
          icon,
          size: size * 0.46,
          color: active ? Colors.white : palette.ink,
        ),
      ),
    );
  }
}
