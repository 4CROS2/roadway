import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Vertices, VertexMode;

import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/features/vehicle/presentation/model/glb_mesh.dart';

/// A vehicle mesh prepared for drawing: per-triangle vertices, normals and
/// colors, with the body in the traveller's paint.
final class VehicleMesh {
  VehicleMesh(
    List<GlbPart> parts, {
    required Color paint,
    this.paintMaterial = 'paint',
  }) {
    final int count = parts.fold(
      0,
      (int sum, GlbPart p) => sum + p.triangleCount,
    );
    vertices = Float32List(count * 9);
    normals = Float32List(count * 3);
    colors = Int32List(count);
    gloss = Float32List(count);
    double minX = double.infinity, maxX = -double.infinity;
    double minZ = double.infinity, maxZ = -double.infinity;
    double maxY = -double.infinity;
    int t = 0;
    for (final GlbPart part in parts) {
      final bool body = part.material == paintMaterial;
      // Pure black glass reads as holes; tint it and let it reflect.
      final bool glass =
          part.material.contains('Windows') && !part.material.contains('Trim');
      final Color color = body
          ? paint
          : glass
          ? const Color(0xFF1B2430)
          : part.color;
      final double shine = body || glass ? 1 : part.metallic.clamp(0, 1) * 0.6;
      final Float32List p = part.positions;
      for (int i = 0; i < p.length; i += 9, t++) {
        vertices.setRange(t * 9, t * 9 + 9, p, i);
        final double ux = p[i + 3] - p[i],
            uy = p[i + 4] - p[i + 1],
            uz = p[i + 5] - p[i + 2];
        final double vx = p[i + 6] - p[i],
            vy = p[i + 7] - p[i + 1],
            vz = p[i + 8] - p[i + 2];
        double nx = uy * vz - uz * vy,
            ny = uz * vx - ux * vz,
            nz = ux * vy - uy * vx;
        final double len = math.sqrt(nx * nx + ny * ny + nz * nz);
        if (len > 0) {
          nx /= len;
          ny /= len;
          nz /= len;
        }
        normals
          ..[t * 3] = nx
          ..[t * 3 + 1] = ny
          ..[t * 3 + 2] = nz;
        colors[t] = color.toARGB32();
        gloss[t] = shine;
        for (int k = 0; k < 9; k += 3) {
          minX = math.min(minX, p[i + k]);
          maxX = math.max(maxX, p[i + k]);
          maxY = math.max(maxY, p[i + k + 1]);
          minZ = math.min(minZ, p[i + k + 2]);
          maxZ = math.max(maxZ, p[i + k + 2]);
        }
      }
    }
    footprint = Rect.fromLTRB(minX, minZ, maxX, maxZ);
    height = maxY;
  }

  late final Float32List vertices;
  late final Float32List normals;
  late final Int32List colors;
  late final Float32List gloss;

  /// Ground rectangle (x, z) and roof height, in metres.
  late final Rect footprint;
  late final double height;

  int get triangleCount => colors.length;
  final String paintMaterial;
}

/// Draws a [VehicleMesh] in perspective, turned by [yaw] and tilted by
/// [pitch], lit from the upper front with a soft specular on the paint and a
/// contact shadow under it. Triangles are depth-sorted (painter's algorithm),
/// which is enough for a closed car body at this detail.
class VehicleMeshPainter extends CustomPainter {
  VehicleMeshPainter({
    required this.mesh,
    required this.yaw,
    required this.pitch,
    required this.shadow,
    super.repaint,
  });

  final VehicleMesh mesh;
  final ValueGetter<double> yaw;
  final double pitch;
  final Color shadow;

  static const double _distance = 10.5;

  @override
  void paint(Canvas canvas, Size size) {
    final double turn = -yaw();
    final double cy = math.cos(turn), sy = math.sin(turn);
    final double cp = math.cos(pitch), sp = math.sin(pitch);
    final Rect f = mesh.footprint;
    final double centerX = f.center.dx, centerZ = f.center.dy;
    final double centerY = mesh.height * 0.45;
    final double scale = size.width / 5.6 * _distance;
    final Offset origin = Offset(size.width / 2, size.height * 0.52);

    // Model point to camera space, then to the screen.
    (double, double, double) toCamera(double x, double y, double z) {
      x -= centerX;
      y -= centerY;
      z -= centerZ;
      final double rx = x * cy + z * sy;
      final double rz = -x * sy + z * cy;
      final double ty = y * cp - rz * sp;
      final double tz = y * sp + rz * cp;
      return (rx, ty, tz);
    }

    Offset project(double x, double y, double z) {
      final double w = scale / (_distance - z);
      return Offset(origin.dx + x * w, origin.dy - y * w);
    }

    // Contact shadow: the footprint on the ground, blurred.
    final Path ground = Path();
    final List<(double, double)> corners = <(double, double)>[
      (f.left, f.top),
      (f.right, f.top),
      (f.right, f.bottom),
      (f.left, f.bottom),
    ];
    for (int i = 0; i < corners.length; i++) {
      final (double x, double y, double z) = toCamera(
        corners[i].$1,
        0,
        corners[i].$2,
      );
      final Offset point = project(x, y, z);
      i == 0
          ? ground.moveTo(point.dx, point.dy)
          : ground.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      ground..close(),
      Paint()
        ..color = shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );

    final int count = mesh.triangleCount;
    final Float32List v = mesh.vertices;
    final Float32List screen = Float32List(count * 6);
    final Float64List depth = Float64List(count);
    final Int32List shaded = Int32List(count);
    // Light from the upper front-left of the camera; view along +z.
    const double lx = -0.35, ly = 0.8, lz = 0.48;
    const double hx = -0.18, hy = 0.42, hz = 0.89;

    for (int t = 0; t < count; t++) {
      double z = 0;
      for (int k = 0; k < 3; k++) {
        final int i = t * 9 + k * 3;
        final (double x, double y, double cz) = toCamera(
          v[i],
          v[i + 1],
          v[i + 2],
        );
        final Offset p = project(x, y, cz);
        screen[t * 6 + k * 2] = p.dx;
        screen[t * 6 + k * 2 + 1] = p.dy;
        z += cz;
      }
      depth[t] = z;

      final double nx0 = mesh.normals[t * 3],
          ny0 = mesh.normals[t * 3 + 1],
          nz0 = mesh.normals[t * 3 + 2];
      final double nx = nx0 * cy + nz0 * sy;
      final double nzr = -nx0 * sy + nz0 * cy;
      final double ny = ny0 * cp - nzr * sp;
      final double nz = ny0 * sp + nzr * cp;
      // Double-sided: face the normal toward the camera.
      final double flip = nz < 0 ? -1 : 1;
      final double diffuse = math.max(0, flip * (nx * lx + ny * ly + nz * lz));
      final double spec = math
          .pow(math.max(0, flip * (nx * hx + ny * hy + nz * hz)), 24)
          .toDouble();
      final int argb = mesh.colors[t];
      final double light = 0.42 + 0.68 * diffuse;
      final double highlight = spec * 0.55 * mesh.gloss[t];
      int channel(int shift) {
        final double c = ((argb >> shift) & 0xFF) / 255 * light + highlight;
        return (c.clamp(0, 1) * 255).round();
      }

      shaded[t] =
          (argb & 0xFF000000) |
          (channel(16) << 16) |
          (channel(8) << 8) |
          channel(0);
    }

    // Far to near.
    final List<int> order = List<int>.generate(count, (int i) => i)
      ..sort((int a, int b) => depth[a].compareTo(depth[b]));
    final Float32List positions = Float32List(count * 6);
    final Int32List colors = Int32List(count * 3);
    for (int i = 0; i < count; i++) {
      final int t = order[i];
      positions.setRange(i * 6, i * 6 + 6, screen, t * 6);
      colors
        ..[i * 3] = shaded[t]
        ..[i * 3 + 1] = shaded[t]
        ..[i * 3 + 2] = shaded[t];
    }
    canvas.drawVertices(
      Vertices.raw(VertexMode.triangles, positions, colors: colors),
      BlendMode.dst,
      Paint()..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant VehicleMeshPainter oldDelegate) =>
      !identical(oldDelegate.mesh, mesh) ||
      oldDelegate.pitch != pitch ||
      oldDelegate.shadow != shadow;
}
