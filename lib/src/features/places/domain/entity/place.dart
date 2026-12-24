import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// A kind of stop on the road. Every screen of the places feature works for
/// any of them; only the category changes.
enum PlaceCategory {
  lodging(
    apiName: 'lodging',
    title: 'Hospedajes',
    singular: 'hospedaje',
    defaultRadius: 5000,
  ),
  fuel(
    apiName: 'fuel',
    title: 'Gasolineras',
    singular: 'gasolinera',
    defaultRadius: 5000,
  ),
  charging(
    apiName: 'charging',
    title: 'Electrolineras',
    singular: 'electrolinera',
    defaultRadius: 25000,
  );

  const PlaceCategory({
    required this.apiName,
    required this.title,
    required this.singular,
    required this.defaultRadius,
  });

  /// The category's name in the Roadway API (`/api/places?category=`).
  final String apiName;

  /// Plural, for titles ("Hospedajes").
  final String title;

  /// Singular, in lower case ("hospedaje").
  final String singular;

  /// Search radius in metres when the traveller has not picked one; charging
  /// stations are sparse, so they start wider.
  final int defaultRadius;

  static PlaceCategory? fromApi(String value) {
    for (final PlaceCategory category in values) {
      if (category.apiName == value) return category;
    }
    return null;
  }
}

/// One opening span; [day] counts from Sunday (0) to Saturday (6) and times
/// are local "HH:MM". [close] is null for a span that never closes.
final class OpenPeriod extends Equatable {
  const OpenPeriod({required this.day, required this.open, this.close});

  final int day;
  final String open;
  final String? close;

  @override
  List<Object?> get props => <Object?>[day, open, close];
}

/// When a place is open.
final class OpenHours extends Equatable {
  const OpenHours({
    this.alwaysOpen = false,
    this.periods = const <OpenPeriod>[],
  });

  final bool alwaysOpen;
  final List<OpenPeriod> periods;

  /// "Abierto 24 horas", "Hoy: 08:00–17:00" or "Hoy: cerrado" for [now].
  String? summary(DateTime now) {
    if (alwaysOpen) return 'Abierto 24 horas';
    if (periods.isEmpty) return null;
    final int today = now.weekday % 7;
    final List<OpenPeriod> spans = <OpenPeriod>[
      for (final OpenPeriod period in periods)
        if (period.day == today) period,
    ];
    if (spans.isEmpty) return 'Hoy: cerrado';
    return 'Hoy: ${spans.map((OpenPeriod s) => s.close == null ? 'desde ${s.open}' : '${s.open}–${s.close}').join(', ')}';
  }

  @override
  List<Object?> get props => <Object?>[alwaysOpen, periods];
}

/// A place the traveller can head to.
final class Place extends Equatable {
  const Place({
    required this.id,
    required this.name,
    required this.category,
    required this.point,
    this.address = '',
    this.locality = '',
    this.distance,
    this.routeOffset,
    this.phone,
    this.website,
    this.brand,
    this.openHours,
  });

  final String id;
  final String name;
  final PlaceCategory category;
  final GeoPoint point;

  /// Street address; may be empty.
  final String address;

  /// Town, postcode and country ("Medellín, 050012, Colombia").
  final String locality;

  /// Straight-line distance in metres from the searched point.
  final double? distance;

  /// Metres along the route, from its start, where the place is reached
  /// (searches along a route only).
  final double? routeOffset;
  final String? phone;
  final String? website;
  final String? brand;
  final OpenHours? openHours;

  /// The best one-line description of where it is.
  String get where {
    if (address.isNotEmpty && locality.isNotEmpty) {
      return '$address · ${locality.split(',').first.trim()}';
    }
    return address.isNotEmpty ? address : locality;
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    category,
    point,
    address,
    locality,
    distance,
    routeOffset,
    phone,
    website,
    brand,
    openHours,
  ];
}

/// What a search found, and the credit its data requires.
final class PlaceSearch extends Equatable {
  const PlaceSearch({
    required this.category,
    required this.places,
    this.attribution = 'Datos: Mapbox',
    this.expiresAt,
  });

  final PlaceCategory category;
  final List<Place> places;
  final String attribution;
  final DateTime? expiresAt;

  @override
  List<Object?> get props => <Object?>[
    category,
    places,
    attribution,
    expiresAt,
  ];
}

/// Great-circle distance in metres between two points.
double distanceBetween(GeoPoint a, GeoPoint b) {
  const double earthRadius = 6371008.8;
  double radians(double degrees) => degrees * math.pi / 180;
  final double dLat = radians(b.latitude - a.latitude);
  final double dLon = radians(b.longitude - a.longitude);
  final double h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(radians(a.latitude)) *
          math.cos(radians(b.latitude)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * earthRadius * math.asin(math.min(1, math.sqrt(h)));
}
