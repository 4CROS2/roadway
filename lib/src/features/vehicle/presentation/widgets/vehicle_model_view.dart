import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/shaders/shader_surface.dart';
import 'package:roadway/src/features/vehicle/presentation/model/glb_mesh.dart';
import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';
import 'package:roadway/src/features/vehicle/presentation/widgets/vehicle_mesh_painter.dart';

final class _VehicleUniforms implements ShaderUniforms {
  const _VehicleUniforms({
    required this.yaw,
    required this.yawBias,
    required this.pitch,
    required this.paint,
    required this.glass,
    required this.trim,
    required this.shadow,
    required this.silhouette,
  });

  final VehicleSilhouette silhouette;
  final ValueListenable<double> yaw;
  final ValueListenable<double>? yawBias;
  final double pitch;
  final Color paint;
  final Color glass;
  final Color trim;
  final Color shadow;

  @override
  void write(UniformWriter writer, Size size) {
    writer
      ..size(size)
      ..float(yaw.value + (yawBias?.value ?? 0))
      ..float(pitch)
      ..color(paint)
      ..color(glass)
      ..color(trim)
      ..color(shadow);
    silhouette.write(writer);
  }

  @override
  bool operator ==(Object other) =>
      other is _VehicleUniforms &&
      identical(other.yaw, yaw) &&
      identical(other.yawBias, yawBias) &&
      other.pitch == pitch &&
      other.paint == paint &&
      other.glass == glass &&
      other.trim == trim &&
      other.shadow == shadow &&
      identical(other.silhouette, silhouette);

  @override
  int get hashCode => Object.hash(
    identityHashCode(yaw),
    identityHashCode(yawBias),
    pitch,
    paint,
    glass,
    trim,
    shadow,
    identityHashCode(silhouette),
  );
}

/// The traveller's vehicle rendered in 3D by a raymarching shader, in its own
/// paint color. Drag sideways to turn it; it keeps turning with the fling and
/// settles. It repaints only while it moves.
class VehicleModelView extends StatefulWidget {
  const VehicleModelView({
    super.key,
    required this.paint,
    required this.semanticLabel,
    this.silhouette = VehicleSilhouette.midSizeSuv,
    this.mesh,
    this.initialYaw = 0.62,
    this.pitch = 0.26,
    this.yawBias,
  });

  /// Added to the turn, for turning the car with something else, such as the
  /// page's scroll.
  final ValueListenable<double>? yawBias;

  final Color paint;
  final String semanticLabel;

  /// The body shape to render while [mesh] loads, or without one.
  final VehicleSilhouette silhouette;

  /// A real model of the vehicle; drawn in place of the silhouette once
  /// loaded.
  final Future<List<GlbPart>>? mesh;

  /// Radians around the vehicle; 0 looks at its right side, positive values
  /// swing toward the front.
  final double initialYaw;
  final double pitch;

  @override
  State<VehicleModelView> createState() => _VehicleModelViewState();
}

class _VehicleModelViewState extends State<VehicleModelView>
    with SingleTickerProviderStateMixin {
  static const double _introTurn = 1.1;
  static const double _semanticStep = math.pi / 4;

  late final AnimationController _yaw = AnimationController.unbounded(
    vsync: this,
    value: widget.initialYaw - _introTurn,
  );
  bool _introStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_introStarted) return;
    _introStarted = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _yaw.value = widget.initialYaw;
    } else {
      _yaw.animateTo(
        widget.initialYaw,
        duration: const Duration(milliseconds: 1600),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _yaw.dispose();
    super.dispose();
  }

  // The car follows the finger: dragging right turns its near side right,
  // as if pushing the turntable.
  void _onDragUpdate(DragUpdateDetails details, double width) {
    _yaw.stop();
    _yaw.value += details.delta.dx / width * math.pi;
  }

  void _onDragEnd(DragEndDetails details, double width) {
    final double velocity =
        details.velocity.pixelsPerSecond.dx / width * math.pi;
    if (velocity.abs() < 0.05) return;
    _yaw.animateWith(FrictionSimulation(0.12, _yaw.value, velocity));
  }

  void _turnBy(double radians) {
    _yaw.animateTo(
      _yaw.value + radians,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  Listenable get _repaint => widget.yawBias == null
      ? _yaw
      : Listenable.merge(<Listenable>[_yaw, widget.yawBias!]);

  (List<GlbPart>, Color, VehicleMesh)? _mesh;

  /// Prepares the mesh once per model and paint.
  VehicleMesh _meshFor(List<GlbPart> parts) {
    final (List<GlbPart>, Color, VehicleMesh)? cached = _mesh;
    if (cached != null &&
        identical(cached.$1, parts) &&
        cached.$2 == widget.paint) {
      return cached.$3;
    }
    final VehicleMesh mesh = VehicleMesh(parts, paint: widget.paint);
    _mesh = (parts, widget.paint, mesh);
    return mesh;
  }

  Widget _shader(RoadwayPalette palette) => ShaderSurface<_VehicleUniforms>(
    shader: AppShader.vehicle,
    repaint: widget.yawBias == null
        ? _yaw
        : Listenable.merge(<Listenable>[_yaw, widget.yawBias!]),
    uniforms: _VehicleUniforms(
      yaw: _yaw,
      yawBias: widget.yawBias,
      pitch: widget.pitch,
      paint: widget.paint,
      glass: palette.glass,
      trim: const Color(0xFF2A2D33),
      shadow: palette.ink.withValues(alpha: 0.32),
      silhouette: widget.silhouette,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = math.max(1, constraints.maxWidth);
        return Semantics(
          label: widget.semanticLabel,
          hint: 'Desliza a los lados para girarlo',
          onIncrease: () => _turnBy(_semanticStep),
          onDecrease: () => _turnBy(-_semanticStep),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (DragUpdateDetails d) =>
                _onDragUpdate(d, width),
            onHorizontalDragEnd: (DragEndDetails d) => _onDragEnd(d, width),
            child: RepaintBoundary(
              child: FutureBuilder<List<GlbPart>>(
                future: widget.mesh,
                builder:
                    (
                      BuildContext context,
                      AsyncSnapshot<List<GlbPart>> snapshot,
                    ) {
                      final List<GlbPart>? parts = snapshot.data;
                      if (parts != null) {
                        return CustomPaint(
                          size: Size.infinite,
                          painter: VehicleMeshPainter(
                            mesh: _meshFor(parts),
                            yaw: () =>
                                _yaw.value + (widget.yawBias?.value ?? 0),
                            pitch: widget.pitch,
                            shadow: palette.ink.withValues(alpha: 0.28),
                            repaint: _repaint,
                          ),
                        );
                      }
                      return _shader(palette);
                    },
              ),
            ),
          ),
        );
      },
    );
  }
}
