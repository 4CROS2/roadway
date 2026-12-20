import 'dart:ui';

import 'package:roadway/src/core/ui/shaders/shader_surface.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// The shape the vehicle shader renders, in metres: a side profile extruded to
/// the body width, the wheels, where the glass and lights sit, and how much the
/// greenhouse tucks in. The x axis runs front (+) to rear (-), y is up from
/// the ground.
final class VehicleSilhouette {
  const VehicleSilhouette({
    required this.profile,
    required this.halfWidth,
    required this.axleX,
    required this.wheelRadius,
    required this.track,
    required this.beltY,
    required this.glassTopY,
    required this.frontGlassX,
    required this.bPillarX,
    required this.rearGlassX,
    required this.headlightY,
    required this.tailLightY,
    required this.greenhouseTaper,
    this.roofRails,
  });

  /// Side outline, counter-clockwise from the rear bottom corner.
  final List<Offset> profile;
  final double halfWidth;

  /// Distance of each axle from the middle of the wheelbase.
  final double axleX;
  final double wheelRadius;

  /// Distance of each wheel's centre from the car's centre line.
  final double track;

  /// Heights between which the side windows run.
  final double beltY;
  final double glassTopY;

  /// Where the side glass starts at the front and ends at the rear, and the
  /// B-pillar between them.
  final double frontGlassX;
  final double bPillarX;
  final double rearGlassX;

  /// Bottom and top of the headlight and tail-light bands.
  final (double, double) headlightY;
  final (double, double) tailLightY;

  /// How much narrower the roof is than the body, each side.
  final double greenhouseTaper;

  /// Front and rear end of the roof rails, when fitted.
  final (double, double)? roofRails;

  double get frontX => profile.map((Offset p) => p.dx).reduce(_max);
  double get rearX => profile.map((Offset p) => p.dx).reduce(_min);
  double get height => profile.map((Offset p) => p.dy).reduce(_max);

  static double _max(double a, double b) => a > b ? a : b;
  static double _min(double a, double b) => a < b ? a : b;

  /// Writes the shape uniforms, in the order the shader declares them.
  void write(UniformWriter writer) {
    for (int i = 0; i < profile.length; i += 2) {
      writer
        ..vec2(profile[i].dx, profile[i].dy)
        ..vec2(profile[i + 1].dx, profile[i + 1].dy);
    }
    final (double, double) rails = roofRails ?? (0, 0);
    writer
      ..vec2(halfWidth, axleX)
      ..vec2(wheelRadius, track)
      ..vec2(beltY, glassTopY)
      ..vec2(frontGlassX, bPillarX)
      ..vec2(rearGlassX, rails.$1)
      ..vec2(rails.$2, roofRails == null ? 0 : 1)
      ..vec2(headlightY.$1, headlightY.$2)
      ..vec2(tailLightY.$1, tailLightY.$2)
      ..vec2(frontX, rearX)
      ..vec2(height, greenhouseTaper);
  }

  /// A mid-size SUV: upright tailgate, long flat roof. The fallback for models
  /// without their own silhouette.
  static const VehicleSilhouette midSizeSuv = VehicleSilhouette(
    profile: <Offset>[
      Offset(-2.22, 0.36),
      Offset(2.20, 0.36),
      Offset(2.30, 0.62),
      Offset(2.27, 0.86),
      Offset(2.10, 1.00),
      Offset(1.10, 1.12),
      Offset(0.30, 1.66),
      Offset(-1.55, 1.72),
      Offset(-2.10, 1.66),
      Offset(-2.26, 1.30),
      Offset(-2.31, 0.92),
      Offset(-2.30, 0.55),
    ],
    halfWidth: 0.92,
    axleX: 1.40,
    wheelRadius: 0.39,
    track: 0.80,
    beltY: 1.13,
    glassTopY: 1.69,
    frontGlassX: 0.18,
    bPillarX: -0.55,
    rearGlassX: -1.90,
    headlightY: (0.84, 0.97),
    tailLightY: (0.98, 1.12),
    greenhouseTaper: 0.17,
    roofRails: (0.35, -1.65),
  );

  /// Toyota Corolla Cross (current generation): 4.46 m long, 1.83 m wide,
  /// 1.62 m tall, 2.64 m wheelbase. Low hood, steeply raked windshield, a roof
  /// that falls to a sloped hatch, a belt line that kicks up at the rear,
  /// slim headlights and wrap-around tail-lights.
  static const VehicleSilhouette toyotaCorollaCross = VehicleSilhouette(
    profile: <Offset>[
      Offset(-2.12, 0.32),
      Offset(2.16, 0.32),
      Offset(2.25, 0.55),
      Offset(2.24, 0.78),
      Offset(2.02, 0.95),
      Offset(0.95, 1.07),
      Offset(0.05, 1.55),
      Offset(-1.05, 1.62),
      Offset(-1.85, 1.52),
      Offset(-2.12, 1.18),
      Offset(-2.22, 0.95),
      Offset(-2.22, 0.55),
    ],
    halfWidth: 0.91,
    axleX: 1.32,
    wheelRadius: 0.35,
    track: 0.79,
    beltY: 1.10,
    glassTopY: 1.53,
    frontGlassX: 0.45,
    bPillarX: -0.55,
    rearGlassX: -1.62,
    headlightY: (0.80, 0.88),
    tailLightY: (0.98, 1.08),
    greenhouseTaper: 0.16,
    roofRails: (-0.05, -1.65),
  );
}

/// Picks the silhouette for a vehicle: a hand-tuned one for known models, the
/// mid-size SUV otherwise.
abstract final class VehicleSilhouettes {
  static const Map<String, VehicleSilhouette> _byModel =
      <String, VehicleSilhouette>{
        'toyota corolla cross': VehicleSilhouette.toyotaCorollaCross,
      };

  static VehicleSilhouette of(Vehicle vehicle) =>
      _byModel['${vehicle.make} ${vehicle.model}'.toLowerCase().trim()] ??
      VehicleSilhouette.midSizeSuv;
}
