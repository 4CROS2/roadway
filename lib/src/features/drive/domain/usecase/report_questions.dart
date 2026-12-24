import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_line.dart';

/// Which report to ask the traveller about: one at a time, and each only
/// once.
final class ReportQuestions {
  /// Metres from which an unconfirmed report can be seen.
  static const double _near = 150;

  /// Metres after which the traveller no longer remembers it.
  static const double _left = 500;

  final Set<String> _asked = <String>{};
  RoadReport? _current;

  /// The question for a vehicle at [position], if any. Unconfirmed reports
  /// ([RoadReports.toVerify]) are asked when close, any other only once
  /// [passed].
  RoadReport? next({
    required GeoPoint position,
    required RoadReports reports,
    required List<RoadReport> passed,
  }) {
    final RoadReport? current = _current;
    if (current != null) {
      if (RouteLine.metres(position, current.point) <= _left) return current;
      _current = null;
    }
    RoadReport? nearest;
    double best = double.infinity;
    void consider(Iterable<RoadReport> candidates, double within) {
      for (final RoadReport report in candidates) {
        if (report.mine || _asked.contains(report.id)) continue;
        final double distance = RouteLine.metres(position, report.point);
        if (distance > within || distance >= best) continue;
        nearest = report;
        best = distance;
      }
    }

    consider(reports.toVerify, _near);
    if (nearest == null) consider(passed, _left);
    if (nearest case final RoadReport report) _asked.add(report.id);
    return _current = nearest;
  }

  /// The question was answered, or no longer matters.
  void close() => _current = null;

  /// The traveller already said what they know about [id].
  void settle(String id) => _asked.add(id);
}
