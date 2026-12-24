part of 'places_cubit.dart';

enum PlacesStatus {
  /// Nothing asked yet.
  initial,

  /// Waiting for the traveller's position.
  locating,

  /// Asking for places around [PlacesState.center].
  loading,
  success,
  failure,
}

/// Why the last search failed.
enum PlacesFailure {
  /// The device did not give a position (refused, off or too slow).
  location,

  /// The places could not be fetched.
  unavailable,
}

final class PlacesState extends Equatable {
  const PlacesState({
    required this.category,
    required this.radius,
    this.status = PlacesStatus.initial,
    this.center,
    this.centerName,
    this.places = const <Place>[],
    this.selectedId,
    this.attribution = 'Datos: Mapbox',
    this.failure,
    this.searchArea,
    this.fromMap = false,
  });

  final PlaceCategory category;
  final PlacesStatus status;

  /// The point searched around: the traveller, a destination or a spot of
  /// the map.
  final GeoPoint? center;

  /// What [center] is ("Guatapé"); null for the traveller's position or a
  /// spot of the map.
  final String? centerName;

  /// Search radius in metres.
  final int radius;
  final List<Place> places;
  final String? selectedId;
  final String attribution;
  final PlacesFailure? failure;

  /// Where the map was moved to, when it is far enough from [center] to
  /// offer searching there.
  final GeoPoint? searchArea;

  /// Whether [center] is a spot the traveller moved the map to.
  final bool fromMap;

  /// The radius choices offered.
  static const List<int> radii = <int>[2000, 5000, 10000, 25000];

  Place? get selected {
    for (final Place place in places) {
      if (place.id == selectedId) return place;
    }
    return null;
  }

  bool get isBusy =>
      status == PlacesStatus.locating || status == PlacesStatus.loading;

  bool get isEmpty => status == PlacesStatus.success && places.isEmpty;

  /// "cerca de ti", "cerca de Guatapé" or "en esta zona".
  String get whereLabel {
    if (centerName case final String name when name.isNotEmpty) {
      return 'cerca de $name';
    }
    return fromMap ? 'en esta zona' : 'cerca de ti';
  }

  PlacesState copyWith({
    PlacesStatus? status,
    ValueGetter<GeoPoint?>? center,
    ValueGetter<String?>? centerName,
    int? radius,
    List<Place>? places,
    ValueGetter<String?>? selectedId,
    String? attribution,
    ValueGetter<PlacesFailure?>? failure,
    ValueGetter<GeoPoint?>? searchArea,
    bool? fromMap,
  }) {
    return PlacesState(
      category: category,
      status: status ?? this.status,
      center: center != null ? center() : this.center,
      centerName: centerName != null ? centerName() : this.centerName,
      radius: radius ?? this.radius,
      places: places ?? this.places,
      selectedId: selectedId != null ? selectedId() : this.selectedId,
      attribution: attribution ?? this.attribution,
      failure: failure != null ? failure() : this.failure,
      searchArea: searchArea != null ? searchArea() : this.searchArea,
      fromMap: fromMap ?? this.fromMap,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    category,
    status,
    center,
    centerName,
    radius,
    places,
    selectedId,
    attribution,
    failure,
    searchArea,
    fromMap,
  ];
}
