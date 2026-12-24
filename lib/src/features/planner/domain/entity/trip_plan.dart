import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';

/// How congested a route is overall.
enum TrafficLevel {
  unknown,
  light,
  moderate,
  heavy;

  static TrafficLevel fromKey(String? key) => switch (key) {
    'light' => light,
    'moderate' => moderate,
    'heavy' => heavy,
    _ => unknown,
  };

  String get label => switch (this) {
    unknown => 'Tráfico sin datos',
    light => 'Tráfico fluido',
    moderate => 'Tráfico moderado',
    heavy => 'Tráfico pesado',
  };
}

/// What a route takes from the tank or battery.
final class EnergyUse extends Equatable {
  const EnergyUse({
    required this.amount,
    required this.unit,
    required this.cost,
    required this.stops,
  });

  /// Litres, or kWh for electric vehicles ([unit]).
  final double amount;
  final String unit;
  final Money cost;

  /// Stops to refuel or recharge, leaving full.
  final int stops;

  bool get electric => unit == 'kWh';

  @override
  List<Object?> get props => <Object?>[amount, unit, cost, stops];
}

/// A toll on a route. [price] is null when its rate is not known.
final class TollCharge extends Equatable {
  const TollCharge({required this.name, required this.point, this.price});

  final String name;
  final GeoPoint point;
  final Money? price;

  @override
  List<Object?> get props => <Object?>[name, point, price];
}

/// The weather the traveller meets at a point of the route.
final class RouteWeather extends Equatable {
  const RouteWeather({
    required this.point,
    required this.eta,
    required this.condition,
    required this.description,
    this.temperature,
    this.precipitationChance,
    this.isDay,
  });

  final GeoPoint point;
  final DateTime eta;
  final SkyCondition condition;
  final String description;
  final double? temperature;

  /// Percent, when forecast by the hour.
  final int? precipitationChance;
  final bool? isDay;

  @override
  List<Object?> get props => <Object?>[
    point,
    eta,
    condition,
    description,
    temperature,
    precipitationChance,
    isDay,
  ];
}

/// Something on the route worth knowing before leaving.
final class RouteAlert extends Equatable {
  const RouteAlert({
    required this.kind,
    required this.message,
    required this.from,
    this.warning = false,
  });

  final String kind;
  final String message;
  final DateTime from;
  final bool warning;

  @override
  List<Object?> get props => <Object?>[kind, message, from, warning];
}

/// A slow stretch of a route: the vertices [from]..[to] of its path.
final class RouteJam extends Equatable {
  const RouteJam({required this.from, required this.to, required this.level});

  final int from;
  final int to;
  final JamLevel level;

  @override
  List<Object?> get props => <Object?>[from, to, level];
}

/// One way to make a drive, fully costed.
final class RouteOption extends Equatable {
  const RouteOption({
    required this.summary,
    required this.path,
    required this.distance,
    required this.duration,
    required this.delay,
    required this.traffic,
    required this.arrival,
    required this.energy,
    required this.tolls,
    required this.tollsTotal,
    required this.tollsUnpriced,
    required this.cost,
    this.typical,
    this.weather,
    this.alerts = const <RouteAlert>[],
    this.jams = const <RouteJam>[],
    this.fastest = false,
    this.cheapest = false,
  });

  /// The main roads ("Autopista Medellín - Bogotá, Vía Guatapé").
  final String summary;
  final List<GeoPoint> path;
  final Kilometers distance;

  /// With traffic; [typical] on an ordinary day.
  final Duration duration;
  final Duration? typical;

  /// What today's traffic adds.
  final Duration delay;
  final TrafficLevel traffic;
  final DateTime arrival;
  final EnergyUse energy;
  final List<TollCharge> tolls;

  /// The known toll prices; [tollsUnpriced] counts the rest.
  final Money tollsTotal;
  final int tollsUnpriced;

  /// Energy plus known tolls.
  final Money cost;

  /// Weather along the route; null when the departure is too far ahead.
  final List<RouteWeather>? weather;
  final List<RouteAlert> alerts;

  /// Where traffic is slow, in order.
  final List<RouteJam> jams;
  final bool fastest;
  final bool cheapest;

  @override
  List<Object?> get props => <Object?>[
    summary,
    path,
    distance,
    duration,
    typical,
    delay,
    traffic,
    arrival,
    energy,
    tolls,
    tollsTotal,
    tollsUnpriced,
    cost,
    weather,
    alerts,
    jams,
    fastest,
    cheapest,
  ];
}

/// The options for one drive.
final class LegPlan extends Equatable {
  const LegPlan({
    required this.origin,
    required this.destination,
    required this.departure,
    required this.options,
  });

  final GeoPoint origin;
  final GeoPoint destination;
  final DateTime departure;
  final List<RouteOption> options;

  @override
  List<Object?> get props => <Object?>[origin, destination, departure, options];
}

/// A planned trip: the drive there and, on a round trip, the drive back.
final class TripPlan extends Equatable {
  const TripPlan({
    required this.outbound,
    required this.currency,
    this.inbound,
    this.weatherFrom,
    this.sources = const <String>[],
  });

  final LegPlan outbound;

  /// The drive back, on a round trip.
  final LegPlan? inbound;
  final String currency;

  /// When the forecast becomes available, for a departure beyond its reach.
  final DateTime? weatherFrom;

  /// Data credits to show (some licenses require it).
  final List<String> sources;

  @override
  List<Object?> get props => <Object?>[
    outbound,
    inbound,
    currency,
    weatherFrom,
    sources,
  ];
}
