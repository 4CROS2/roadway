import 'dart:math' as math;

import 'package:roadway/src/core/geo/geo_polyline.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';

/// Turns a route and what is known along it into what the map draws.
abstract final class DriveSceneBuilder {
  static DriveScene build({
    required RouteOption route,
    required RoadReports reports,
    required List<SpeedCamera> cameras,
    WeatherNow? weather,
  }) {
    final List<GeoPoint> path = route.path;
    final (DrivePrecipitation kind, double intensity) = precipitationOf(
      weather,
    );
    return DriveScene(
      route: path,
      jams: <JamStretch>[
        for (final RouteJam jam in route.jams)
          if (jam.from >= 0 && jam.from < jam.to && jam.to < path.length)
            JamStretch(
              points: path.sublist(jam.from, jam.to + 1),
              level: jam.level,
            ),
      ],
      signs: <DriveSign>[
        for (final SpeedCamera camera in cameras)
          DriveSign(
            id: 'camera-${camera.id}',
            kind: .speedCamera,
            point: camera.point,
            speedLimit: camera.speedLimit,
          ),
        for (final RoadReport report in reports.visible)
          DriveSign(
            id: 'report-${report.id}',
            kind: report.kind,
            point: report.point,
          ),
      ],
      tolls: <DriveToll>[
        for (final (int i, TollCharge toll) in route.tolls.indexed)
          DriveToll(
            id: 'toll-$i',
            name: toll.name,
            point: toll.point,
            heading: _headingAt(path, toll.point),
            price: switch (toll.price) {
              final price? => Formatters.money(price),
              null => 'Sin tarifa',
            },
          ),
      ],
      weather: <DriveWeatherPin>[
        for (final (int i, RouteWeather stop)
            in (route.weather ?? const <RouteWeather>[]).indexed)
          // The first one is where the vehicle leaves from.
          if (i > 0)
            DriveWeatherPin(
              id: 'weather-$i',
              point: stop.point,
              label: <String>[
                if (stop.temperature case final double celsius)
                  Formatters.degrees(celsius),
                stop.description,
              ].join(' '),
            ),
      ],
      precipitation: kind,
      precipitationIntensity: intensity,
    );
  }

  /// What to let fall over the map, and how hard (0..1).
  static (DrivePrecipitation, double) precipitationOf(WeatherNow? weather) {
    final DrivePrecipitation kind = switch (weather?.condition) {
      .drizzle ||
      .rain ||
      .heavyRain ||
      .freezingRain ||
      .thunderstorm => DrivePrecipitation.rain,
      .snow || .heavySnow => DrivePrecipitation.snow,
      _ => DrivePrecipitation.none,
    };
    if (kind == .none) return (kind, 0);
    // 10 mm/h is a downpour.
    return (kind, (weather!.precipitation / 10).clamp(0.2, 1.0).toDouble());
  }

  /// The way traffic flows on [path] where it passes closest to [point].
  static double _headingAt(List<GeoPoint> path, GeoPoint point) {
    if (path.length < 2) return 0;
    final double shrink = math.cos(point.latitude * math.pi / 180);
    int nearest = 0;
    double best = double.infinity;
    for (int i = 0; i < path.length; i++) {
      final double dLat = path[i].latitude - point.latitude;
      final double dLon = (path[i].longitude - point.longitude) * shrink;
      final double distance = dLat * dLat + dLon * dLon;
      if (distance < best) {
        best = distance;
        nearest = i;
      }
    }
    return GeoPolyline.bearing(
      path[math.max(0, nearest - 1)],
      path[math.min(path.length - 1, nearest + 1)],
    );
  }
}
