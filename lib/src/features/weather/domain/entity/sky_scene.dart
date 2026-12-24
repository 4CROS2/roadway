import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';

/// The moon's eight named phases, from new to waning crescent.
enum MoonPhase {
  newMoon('Luna nueva'),
  waxingCrescent('Luna creciente'),
  firstQuarter('Cuarto creciente'),
  waxingGibbous('Gibosa creciente'),
  fullMoon('Luna llena'),
  waningGibbous('Gibosa menguante'),
  lastQuarter('Cuarto menguante'),
  waningCrescent('Luna menguante');

  const MoonPhase(this.label);

  final String label;

  /// The phase for an [age] in 0..1 of the synodic month (0 is new, 0.5 is
  /// full); each name covers an eighth of the cycle around its moment.
  static MoonPhase ofAge(double age) =>
      values[((age * 8) + 0.5).floor() % values.length];
}

/// Everything the animated sky draws, as amounts in 0..1. Derived from the
/// latest report, the clock and where the traveller is; pure, so the header
/// only paints it.
final class SkyScene extends Equatable {
  const SkyScene({
    required this.daylight,
    required this.cloudCover,
    required this.moonAge,
    this.rain = 0,
    this.snow = 0,
    this.fog = 0,
    this.storm = 0,
    this.cold = 0,
    this.southern = false,
  });

  /// Builds the scene for [now]. Without [weather] the sky is clear and,
  /// without [position] either, day and night follow the local clock.
  factory SkyScene.at({
    required DateTime now,
    WeatherNow? weather,
    GeoPoint? position,
  }) {
    final GeoPoint? where = position ?? weather?.point;
    final double daylight = where == null
        ? _clockDaylight(now.toLocal())
        : _smoothstep(-8, 4, sunElevation(now, where));
    final double age = ageOfMoon(now);
    if (weather == null) {
      return SkyScene(
        daylight: daylight,
        cloudCover: 0.1,
        moonAge: age,
        southern: (where?.latitude ?? 1) < 0,
      );
    }
    final _Sky sky = _skyOf(weather.condition);
    // Precipitation the condition does not name yet (light showers).
    final double measured = (weather.precipitation / 8).clamp(0.0, 1.0);
    final double? temperature = weather.temperature;
    final double chill = temperature == null
        ? 0
        : ((12 - temperature) / 12).clamp(0.0, 1.0);
    final bool frozen = sky.snow > 0 || sky.freezing;
    return SkyScene(
      daylight: daylight,
      cloudCover: sky.cloud,
      moonAge: age,
      rain: sky.snow > 0 ? 0 : math.max(sky.rain, measured),
      snow: sky.snow,
      fog: sky.fog,
      storm: sky.storm,
      cold: frozen ? math.max(chill, 0.7) : chill,
      southern: weather.point.latitude < 0,
    );
  }

  /// 0 at night, 1 in full day; twilight in between.
  final double daylight;
  final double cloudCover;
  final double rain;
  final double snow;
  final double fog;
  final double storm;

  /// How cold it feels: 0 from 12 °C up, 1 at 0 °C and below.
  final double cold;

  /// Age of the moon in its synodic month, 0..1 (0 new, 0.5 full).
  final double moonAge;

  /// South of the equator the lit side of the moon is mirrored.
  final bool southern;

  MoonPhase get moonPhase => MoonPhase.ofAge(moonAge);

  /// Lit fraction of the moon's disc.
  double get moonIllumination => (1 - math.cos(2 * math.pi * moonAge)) / 2;

  /// How much of the open sky shows between the clouds, 0..1: what lets the
  /// sun, the moon and the stars through. A low grey sky (rain, drizzle,
  /// snow, a storm) or dense fog hides them all; scattered clouds only part
  /// of the time.
  double get orbVisibility {
    final double precipitation = math.max(rain, math.max(snow, storm));
    return (1 - _smoothstep(0.3, 0.8, cloudCover)) *
        (1 - _smoothstep(0, 0.15, precipitation)) *
        (1 - _smoothstep(0.3, 0.8, fog));
  }

  /// Stars show only at night, and only through open sky.
  double get starVisibility => (1 - daylight) * orbVisibility;

  /// Whether the sky reads dark (night, a storm, or a clear blue day), so
  /// text and status bar icons over it go light. Grey overcast or fog by day
  /// is bright and takes dark text.
  bool get darkSky =>
      daylight < 0.45 || storm > 0.4 || (cloudCover < 0.6 && fog < 0.5);

  static const double _synodicMonth = 29.530588853;

  /// Julian date of a known new moon (2000-01-06 18:14 UTC).
  static const double _knownNewMoon = 2451550.26;

  static double _julian(DateTime time) =>
      time.toUtc().millisecondsSinceEpoch / Duration.millisecondsPerDay +
      2440587.5;

  /// Age of the moon at [time], 0..1. Accurate to a few hours, plenty to name
  /// and draw the phase.
  static double ageOfMoon(DateTime time) {
    final double cycles = (_julian(time) - _knownNewMoon) / _synodicMonth;
    return cycles - cycles.floorToDouble();
  }

  /// Elevation of the sun above the horizon at [where], in degrees (the low
  /// precision solar position of the Astronomical Almanac, within ~1°).
  static double sunElevation(DateTime time, GeoPoint where) {
    const double rad = math.pi / 180;
    final double n = _julian(time) - 2451545.0;
    final double meanLongitude = (280.460 + 0.9856474 * n) % 360;
    final double anomaly = ((357.528 + 0.9856003 * n) % 360) * rad;
    final double longitude =
        (meanLongitude +
            1.915 * math.sin(anomaly) +
            0.020 * math.sin(2 * anomaly)) *
        rad;
    final double obliquity = (23.439 - 0.0000004 * n) * rad;
    final double ascension = math.atan2(
      math.cos(obliquity) * math.sin(longitude),
      math.cos(longitude),
    );
    final double declination = math.asin(
      math.sin(obliquity) * math.sin(longitude),
    );
    final double sidereal = (18.697374558 + 24.06570982441908 * n) % 24;
    final double hourAngle =
        sidereal * 15 * rad + where.longitude * rad - ascension;
    final double latitude = where.latitude * rad;
    return math.asin(
          math.sin(latitude) * math.sin(declination) +
              math.cos(latitude) * math.cos(declination) * math.cos(hourAngle),
        ) /
        rad;
  }

  /// Day from about 6:00 to 18:00 local time, with an hour of twilight.
  static double _clockDaylight(DateTime local) {
    final double hour = local.hour + local.minute / 60;
    return _smoothstep(5, 7, hour) * (1 - _smoothstep(17.5, 19.5, hour));
  }

  static double _smoothstep(double from, double to, double value) {
    final double t = ((value - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  static _Sky _skyOf(SkyCondition condition) => switch (condition) {
    SkyCondition.clear => const _Sky(cloud: 0.05),
    SkyCondition.mostlyClear => const _Sky(cloud: 0.25),
    SkyCondition.partlyCloudy => const _Sky(cloud: 0.5),
    SkyCondition.overcast => const _Sky(cloud: 0.9),
    SkyCondition.fog => const _Sky(cloud: 0.7, fog: 1),
    SkyCondition.drizzle => const _Sky(cloud: 0.85, rain: 0.3),
    SkyCondition.rain => const _Sky(cloud: 0.9, rain: 0.6),
    SkyCondition.heavyRain => const _Sky(cloud: 1, rain: 1),
    SkyCondition.freezingRain => const _Sky(
      cloud: 0.9,
      rain: 0.6,
      freezing: true,
    ),
    SkyCondition.snow => const _Sky(cloud: 0.9, snow: 0.6),
    SkyCondition.heavySnow => const _Sky(cloud: 1, snow: 1),
    SkyCondition.thunderstorm => const _Sky(cloud: 1, rain: 0.8, storm: 1),
    SkyCondition.unknown => const _Sky(cloud: 0.3),
  };

  @override
  List<Object?> get props => <Object?>[
    daylight,
    cloudCover,
    rain,
    snow,
    fog,
    storm,
    cold,
    moonAge,
    southern,
  ];
}

final class _Sky {
  const _Sky({
    required this.cloud,
    this.rain = 0,
    this.snow = 0,
    this.fog = 0,
    this.storm = 0,
    this.freezing = false,
  });

  final double cloud;
  final double rain;
  final double snow;
  final double fog;
  final double storm;
  final bool freezing;
}
