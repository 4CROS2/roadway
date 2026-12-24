import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Fragment programs bundled with the app (declared under `flutter: shaders:`
/// in pubspec.yaml). Each program is compiled once and shared.
enum AppShader {
  reliefMap('shaders/relief_map.frag'),
  vehicle('shaders/vehicle.frag'),
  sky('shaders/sky.frag'),
  roadSign('shaders/road_sign.frag');

  const AppShader(this.asset);

  final String asset;

  static final Map<AppShader, Future<ui.FragmentProgram>> _programs =
      <AppShader, Future<ui.FragmentProgram>>{};

  Future<ui.FragmentProgram> load() => _programs.putIfAbsent(this, () async {
    try {
      return await ui.FragmentProgram.fromAsset(asset);
    } on Object {
      // Not kept, so the next request tries again.
      _programs.remove(this)?.ignore();
      rethrow;
    }
  });
}

/// Writes uniforms in declaration order, so a shader's Dart side reads like
/// its GLSL `uniform` list instead of a run of raw indices.
final class UniformWriter {
  UniformWriter(this._shader);

  final ui.FragmentShader _shader;
  int _index = 0;

  void float(double value) => _shader.setFloat(_index++, value);

  void vec2(double x, double y) {
    float(x);
    float(y);
  }

  void size(Size size) => vec2(size.width, size.height);

  /// A straight (non-premultiplied) RGBA color in 0..1.
  void color(Color color) {
    float(color.r);
    float(color.g);
    float(color.b);
    float(color.a);
  }
}

/// The values one shader needs for a frame. Implementations are immutable and
/// compare by value, so the surface repaints only when a value changes; values
/// that animate are read in [write] from a [Listenable] passed as `repaint`.
abstract interface class ShaderUniforms {
  void write(UniformWriter writer, Size size);
}

/// Paints [shader] over its whole box with [uniforms].
///
/// While the program loads, or when it cannot (tests, unsupported backends),
/// [placeholder] is shown instead, so a shader never blocks content.
class ShaderSurface<U extends ShaderUniforms> extends StatefulWidget {
  const ShaderSurface({
    super.key,
    required this.shader,
    required this.uniforms,
    this.repaint,
    this.blendMode = BlendMode.srcOver,
    this.placeholder = const SizedBox.expand(),
    this.child,
  });

  final AppShader shader;
  final U uniforms;

  /// Repaints without rebuilding, for uniforms driven by an animation.
  final Listenable? repaint;

  final BlendMode blendMode;
  final Widget placeholder;

  /// Painted above the shader.
  final Widget? child;

  @override
  State<ShaderSurface<U>> createState() => _ShaderSurfaceState<U>();
}

class _ShaderSurfaceState<U extends ShaderUniforms>
    extends State<ShaderSurface<U>> {
  ui.FragmentShader? _fragment;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ShaderSurface<U> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shader != widget.shader) {
      _fragment?.dispose();
      _fragment = null;
      _load();
    }
  }

  Future<void> _load() async {
    final AppShader requested = widget.shader;
    try {
      final ui.FragmentProgram program = await requested.load();
      if (!mounted || requested != widget.shader) return;
      setState(() => _fragment = program.fragmentShader());
    } on Exception catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'roadway shaders',
          context: ErrorDescription('while loading ${requested.asset}'),
          silent: true,
        ),
      );
    }
  }

  @override
  void dispose() {
    _fragment?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui.FragmentShader? fragment = _fragment;
    if (fragment == null) {
      return Stack(
        fit: StackFit.passthrough,
        children: <Widget>[widget.placeholder, ?widget.child],
      );
    }
    return CustomPaint(
      painter: _ShaderPainter<U>(
        fragment: fragment,
        uniforms: widget.uniforms,
        blendMode: widget.blendMode,
        repaint: widget.repaint,
      ),
      child: widget.child ?? const SizedBox.expand(),
    );
  }
}

class _ShaderPainter<U extends ShaderUniforms> extends CustomPainter {
  _ShaderPainter({
    required this.fragment,
    required this.uniforms,
    required this.blendMode,
    super.repaint,
  });

  final ui.FragmentShader fragment;
  final U uniforms;
  final BlendMode blendMode;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    uniforms.write(UniformWriter(fragment), size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = fragment
        ..blendMode = blendMode,
    );
  }

  @override
  bool shouldRepaint(covariant _ShaderPainter<U> oldDelegate) {
    return oldDelegate.fragment != fragment ||
        oldDelegate.uniforms != uniforms ||
        oldDelegate.blendMode != blendMode;
  }
}
