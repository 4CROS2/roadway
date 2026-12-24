import 'dart:math' as math;

/// A value pulled to a target by a critically damped spring: it arrives as
/// fast as it can without swinging past. Solved exactly, so the same elapsed
/// time gives the same value at any frame rate.
final class CriticalSpring {
  CriticalSpring([this.value = 0]);

  double value;

  /// Units per second.
  double velocity = 0;

  /// Moves [dt] seconds towards [target]. [omega] is the stiffness in 1/s:
  /// about 4.7 / [omega] seconds cover 95% of the way.
  void step(double target, double dt, double omega) {
    final double x = value - target;
    final double c = velocity + omega * x;
    final double decay = math.exp(-omega * dt);
    value = target + (x + c * dt) * decay;
    velocity = (velocity - omega * c * dt) * decay;
  }

  /// [step] for compass degrees: turns the shortest way round. [value] stays
  /// unwrapped; see [wrapDegrees].
  void stepAngle(double target, double dt, double omega) =>
      step(value + shortestTurn(value, target), dt, omega);

  void snap(double target) {
    value = target;
    velocity = 0;
  }

  bool isAt(double target, double tolerance) =>
      (value - target).abs() < tolerance && velocity.abs() < tolerance;
}

/// [degrees] in 0..360.
double wrapDegrees(double degrees) {
  final double wrapped = degrees % 360;
  return wrapped == 360 ? 0 : wrapped;
}

/// Signed degrees from [from] to [to], in -180..180.
double shortestTurn(double from, double to) => (to - from + 540) % 360 - 180;
