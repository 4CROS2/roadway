import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/features/drive/domain/entity/drive_progress.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/usecase/route_line.dart';

/// The cameras and reports standing on a route, to warn about the next one.
final class SignWatch {
  SignWatch(this._line);

  /// Signs farther from the route than this, in metres, are of other roads.
  static const double _beside = 50;

  /// Seconds of warning, and its limits in metres.
  static const double _warning = 20;
  static const double _shortest = 300;
  static const double _longest = 1000;

  /// A report stays worth asking about this far behind, in metres.
  static const double _behind = 500;

  final RouteLine _line;
  List<_PlacedSign> _signs = const <_PlacedSign>[];
  List<({RoadReport report, double along})> _reports =
      const <({RoadReport report, double along})>[];

  /// Already warned about: slowing down shortens the warning distance, but
  /// does not take the warning away.
  final Set<String> _warned = <String>{};

  /// Puts [cameras] and [reports] on the route, replacing the previous ones.
  /// Reports nobody confirmed warn only the traveller who made them.
  void place(List<SpeedCamera> cameras, RoadReports reports) {
    _signs = <_PlacedSign>[
      for (final SpeedCamera camera in cameras)
        for (final RouteMatch match in _line.passes(
          camera.point,
          within: _beside,
        ))
          _PlacedSign(
            camera.id,
            RoadSignKind.speedCamera,
            match.along,
            camera.speedLimit,
          ),
      for (final RoadReport report in reports.visible)
        if (report.confirmed || report.mine)
          for (final RouteMatch match in _line.passes(
            report.point,
            within: _beside,
          ))
            _PlacedSign(report.id, report.kind, match.along),
    ]..sort((_PlacedSign a, _PlacedSign b) => a.along.compareTo(b.along));
    _reports = <({RoadReport report, double along})>[
      for (final RoadReport report in <RoadReport>[
        ...reports.toVerify,
        ...reports.visible,
      ])
        if (!report.mine)
          for (final RouteMatch match in _line.passes(
            report.point,
            within: _beside,
          ))
            (report: report, along: match.along),
    ];
  }

  /// The nearest sign ahead of [along], close enough at [speed] (m/s).
  DriveAlert? alert(double along, double speed) {
    final double warning = (speed * _warning).clamp(_shortest, _longest);
    for (final _PlacedSign sign in _signs) {
      // A metre, so a report just made here is not ahead.
      if (sign.along <= along + 1) continue;
      final double distance = sign.along - along;
      if (distance > _longest) return null;
      if (distance > warning && !_warned.contains(sign.id)) continue;
      _warned.add(sign.id);
      return DriveAlert(
        id: sign.id,
        kind: sign.kind,
        distance: Kilometers(distance / 1000),
        speedLimit: sign.speedLimit,
      );
    }
    return null;
  }

  /// Other travellers' reports the vehicle went past a moment ago, having
  /// joined the route at [joined] metres.
  List<RoadReport> passed(double along, {required double joined}) =>
      <RoadReport>[
        for (final (:RoadReport report, along: double at) in _reports)
          if (at >= joined && at <= along && along - at <= _behind) report,
      ];

  /// Keeps the warnings already given on the route this one replaces.
  void inherit(SignWatch previous) => _warned.addAll(previous._warned);
}

final class _PlacedSign {
  const _PlacedSign(this.id, this.kind, this.along, [this.speedLimit]);

  final String id;
  final RoadSignKind kind;

  /// Metres from the start of the route.
  final double along;
  final int? speedLimit;
}
