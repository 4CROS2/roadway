import 'dart:math' as math;
import 'dart:typed_data';

import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_line.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';

/// How long the rest of a route takes.
///
/// A route comes with its total duration and its slow stretches, not with a
/// time per segment: the duration is spread over the segments by length,
/// counting the slow ones for more.
final class RouteTimeline {
  RouteTimeline(
    this._line, {
    required this._duration,
    List<RouteJam> jams = const [],
  }) : _cumulative = _weigh(_line, jams);

  final RouteLine _line;
  final Duration _duration;

  /// Weighted metres from the start to each vertex.
  final Float64List _cumulative;

  /// Time left from [along] metres, with traffic.
  Duration left(double along) {
    if (_cumulative.isEmpty || _cumulative.last <= 0) return Duration.zero;
    final int i = _line.segmentAt(along);
    final double span = _line.lengthAt(i + 1) - _line.lengthAt(i);
    final double t = span == 0
        ? 0
        : ((along - _line.lengthAt(i)) / span).clamp(0, 1);
    final double done =
        _cumulative[i] + (_cumulative[i + 1] - _cumulative[i]) * t;
    return _duration * (1 - done / _cumulative.last);
  }

  static double _weight(JamLevel level) => switch (level) {
    JamLevel.free => 1,
    JamLevel.moderate => 1.5,
    JamLevel.heavy => 2.5,
    JamLevel.severe => 4,
  };

  static Float64List _weigh(RouteLine line, List<RouteJam> jams) {
    final int count = line.points.length;
    final Float64List weights = Float64List(count)..fillRange(0, count, 1);
    for (final RouteJam jam in jams) {
      final int to = math.min(jam.to, count - 1);
      for (int i = math.max(0, jam.from); i < to; i++) {
        weights[i] = math.max(weights[i], _weight(jam.level));
      }
    }
    final Float64List cumulative = Float64List(count);
    for (int i = 1; i < count; i++) {
      cumulative[i] =
          cumulative[i - 1] +
          (line.lengthAt(i) - line.lengthAt(i - 1)) * weights[i - 1];
    }
    return cumulative;
  }
}
