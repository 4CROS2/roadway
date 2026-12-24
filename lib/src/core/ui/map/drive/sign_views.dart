import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_track.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/core/ui/map/signs/road_sign_sprites.dart';

/// A sign planted beside the road, and the side of it the camera sees.
final class PlantedSign {
  PlantedSign._(this.sign, this.position, this.facing);

  /// Plants [sign] facing oncoming traffic. One given on the roadway itself
  /// steps aside to the right shoulder, out of the vehicle's way.
  factory PlantedSign.beside(RouteTrack? route, DriveSign sign) {
    final MercatorPoint point = MercatorPoint.fromGeo(sign.point);
    if (route == null) return PlantedSign._(sign, point, 180);
    final TrackHit hit = route.project(point);
    return PlantedSign._(
      sign,
      hit.offset < _shoulder
          ? route
                .pointAt(hit.along)
                .travel(route.headingAt(hit.along) + 90, _shoulder)
          : point,
      wrapDegrees(hit.heading + 180),
    );
  }

  /// Metres from the middle of the road.
  static const double _shoulder = 7;

  /// Degrees past the edge of a view before changing it, so a camera resting
  /// between two does not flicker.
  static const double _hysteresis = 1.5;

  static const double _step = 360 / RoadSignSprites.views;

  final DriveSign sign;
  final MercatorPoint position;

  /// Compass degrees its face looks towards.
  final double facing;

  /// The rendered view showing, of [RoadSignSprites.views].
  int? view;

  /// The picture on the map; stays until the one of [view] is ready.
  String? shown;

  RoadSignKind get kind => sign.kind;

  /// Turns the sign for a camera looking towards [cameraBearing]; returns
  /// whether it shows another view now.
  bool turnTo(double cameraBearing) {
    final int? current = view;
    // Seen head-on when it faces back at the camera.
    final double turned = wrapDegrees(facing - cameraBearing - 180);
    if (current != null &&
        shortestTurn(current * _step, turned).abs() <=
            _step / 2 + _hysteresis) {
      return false;
    }
    view = (turned / _step).round() % RoadSignSprites.views;
    return true;
  }
}
