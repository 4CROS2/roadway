import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// Something a traveller reported on the road. It is an alert for the others
/// only once [confirmed]: enough different travellers saw it too.
final class RoadReport extends Equatable {
  const RoadReport({
    required this.id,
    required this.kind,
    required this.point,
    required this.createdAt,
    this.confirmed = false,
    this.mine = false,
    this.confirmations = 0,
    this.expiresAt,
  });

  final String id;
  final RoadSignKind kind;
  final GeoPoint point;
  final DateTime createdAt;
  final bool confirmed;

  /// Reported by this traveller, who sees it even before it is confirmed.
  final bool mine;

  /// Other travellers who confirmed it.
  final int confirmations;

  /// When it stops counting unless somebody confirms it again.
  final DateTime? expiresAt;

  bool isExpired(DateTime now) => !(expiresAt?.isAfter(now) ?? true);

  @override
  List<Object?> get props => <Object?>[
    id,
    kind,
    point,
    createdAt,
    confirmed,
    mine,
    confirmations,
    expiresAt,
  ];
}

/// The reports around a stretch of road.
final class RoadReports extends Equatable {
  const RoadReports({
    this.visible = const <RoadReport>[],
    this.toVerify = const <RoadReport>[],
  });

  /// Confirmed ones, and the traveller's own.
  final List<RoadReport> visible;

  /// Unconfirmed ones close by that this traveller can settle; asked, never
  /// shown as an alert.
  final List<RoadReport> toVerify;

  /// Without the ones expired at [now] nor the one called [gone]; this same
  /// object when nothing changes.
  RoadReports current(DateTime now, {String? gone}) {
    bool stays(RoadReport report) =>
        report.id != gone && !report.isExpired(now);
    if (visible.every(stays) && toVerify.every(stays)) return this;
    return RoadReports(
      visible: visible.where(stays).toList(growable: false),
      toVerify: toVerify.where(stays).toList(growable: false),
    );
  }

  @override
  List<Object?> get props => <Object?>[visible, toVerify];
}

/// A fixed speed camera, from map data.
final class SpeedCamera extends Equatable {
  const SpeedCamera({required this.id, required this.point, this.speedLimit});

  final String id;
  final GeoPoint point;

  /// km/h.
  final int? speedLimit;

  @override
  List<Object?> get props => <Object?>[id, point, speedLimit];
}
