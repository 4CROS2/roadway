import 'dart:math' as math;

import 'package:roadway/src/features/drive/domain/usecase/route_line.dart';

/// How much of two routes is the same road, 0..1: the smaller share of either
/// that runs beside the other. Zero when they part for a long stretch.
double routeLikeness(RouteLine a, RouteLine b) =>
    math.min(_shared(a, b), _shared(b, a));

/// Metres apart at which two lines are still the same road.
const double _beside = 60;

/// Metres apart in a row that make another route, however long both are.
const double _longestDetour = 1000;

double _shared(RouteLine line, RouteLine other) {
  if (line.length == 0) return 0;
  final double step = math.max(50, line.length / 400);
  int samples = 0;
  int shared = 0;
  double detour = 0;
  for (double along = 0; along <= line.length; along += step) {
    samples++;
    if (other.nearest(line.pointAt(along), within: _beside) != null) {
      shared++;
      detour = 0;
    } else {
      detour += step;
      if (detour > _longestDetour) return 0;
    }
  }
  return shared / samples;
}
