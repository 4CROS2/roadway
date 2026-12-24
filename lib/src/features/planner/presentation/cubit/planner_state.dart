part of 'planner_cubit.dart';

enum PlannerStatus {
  /// Filling in the trip; no results yet (or they no longer match).
  editing,
  planning,
  planned,
  failure,
}

/// The parts of the trip form that can be wrong.
enum PlannerField { origin, destination, departure, returnAt, vehicle }

final class PlannerState extends Equatable {
  const PlannerState({
    this.origin,
    this.followsLocation = true,
    this.locationDenied = false,
    this.destination,
    this.kind = TripKind.oneWay,
    this.departure,
    this.returnAt,
    this.vehicle,
    this.vehicleLoaded = false,
    this.errors = const <PlannerField, String>{},
    this.attempted = false,
    this.status = PlannerStatus.editing,
    this.plan,
    this.failure,
    this.failureMessage,
    this.outboundIndex = 0,
    this.returnIndex = 0,
    this.showingReturn = false,
    this.saveStatus = Status.initial,
    this.saveMessage,
  });

  /// Where the trip starts; the traveller's position while [followsLocation].
  final PlannerPlace? origin;
  final bool followsLocation;

  /// The device position cannot be had: the origin must be picked.
  final bool locationDenied;
  final PlannerPlace? destination;
  final TripKind kind;

  /// Null leaves now.
  final DateTime? departure;

  /// When the drive back starts, on a round trip.
  final DateTime? returnAt;

  /// The vehicle the trip is costed for; null until loaded or if none.
  final Vehicle? vehicle;
  final bool vehicleLoaded;

  /// What is wrong with the form, by field, in Spanish.
  final Map<PlannerField, String> errors;

  /// Whether the traveller already tried to plan, so every error shows.
  final bool attempted;

  final PlannerStatus status;
  final TripPlan? plan;
  final PlannerFailureReason? failure;
  final String? failureMessage;

  /// The chosen option of each leg.
  final int outboundIndex;
  final int returnIndex;

  /// Whether the results show the drive back.
  final bool showingReturn;

  final Status saveStatus;
  final String? saveMessage;

  bool get planning => status == PlannerStatus.planning;

  /// The error to show for [field]: date errors at once, the rest after the
  /// first attempt.
  String? errorFor(PlannerField field) {
    final String? error = errors[field];
    if (error == null) return null;
    final bool dates =
        field == PlannerField.departure || field == PlannerField.returnAt;
    return attempted || dates ? error : null;
  }

  /// The leg the results show.
  LegPlan? get shownLeg => showingReturn ? plan?.inbound : plan?.outbound;

  int get shownIndex => showingReturn ? returnIndex : outboundIndex;

  RouteOption? get chosenOutbound => _at(plan?.outbound, outboundIndex);

  RouteOption? get chosenReturn => _at(plan?.inbound, returnIndex);

  /// Energy and known tolls of the chosen options, both ways.
  Money? get totalCost {
    final RouteOption? there = chosenOutbound;
    if (there == null) return null;
    final RouteOption? back = chosenReturn;
    return back == null ? there.cost : there.cost + back.cost;
  }

  /// Whether a chosen option has tolls without a known price.
  bool get totalMissesTolls =>
      (chosenOutbound?.tollsUnpriced ?? 0) +
          (chosenReturn?.tollsUnpriced ?? 0) >
      0;

  /// The shown leg as a drive to start, with its chosen route.
  (TripPlanRequest, RouteOption)? get drive {
    final RouteOption? route = showingReturn ? chosenReturn : chosenOutbound;
    if ((route, origin, destination, vehicle) case (
      final RouteOption route,
      final PlannerPlace origin,
      final PlannerPlace destination,
      final Vehicle vehicle,
    ) when route.path.length >= 2) {
      return (
        TripPlanRequest(
          origin: showingReturn ? destination : origin,
          destination: showingReturn ? origin : destination,
          vehicle: vehicle,
        ),
        route,
      );
    }
    return null;
  }

  static RouteOption? _at(LegPlan? leg, int index) {
    if (leg == null || leg.options.isEmpty) return null;
    return leg.options[index.clamp(0, leg.options.length - 1)];
  }

  PlannerState copyWith({
    ValueGetter<PlannerPlace?>? origin,
    bool? followsLocation,
    bool? locationDenied,
    ValueGetter<PlannerPlace?>? destination,
    TripKind? kind,
    ValueGetter<DateTime?>? departure,
    ValueGetter<DateTime?>? returnAt,
    ValueGetter<Vehicle?>? vehicle,
    bool? vehicleLoaded,
    Map<PlannerField, String>? errors,
    bool? attempted,
    PlannerStatus? status,
    ValueGetter<TripPlan?>? plan,
    ValueGetter<PlannerFailureReason?>? failure,
    ValueGetter<String?>? failureMessage,
    int? outboundIndex,
    int? returnIndex,
    bool? showingReturn,
    Status? saveStatus,
    ValueGetter<String?>? saveMessage,
  }) => PlannerState(
    origin: origin != null ? origin() : this.origin,
    followsLocation: followsLocation ?? this.followsLocation,
    locationDenied: locationDenied ?? this.locationDenied,
    destination: destination != null ? destination() : this.destination,
    kind: kind ?? this.kind,
    departure: departure != null ? departure() : this.departure,
    returnAt: returnAt != null ? returnAt() : this.returnAt,
    vehicle: vehicle != null ? vehicle() : this.vehicle,
    vehicleLoaded: vehicleLoaded ?? this.vehicleLoaded,
    errors: errors ?? this.errors,
    attempted: attempted ?? this.attempted,
    status: status ?? this.status,
    plan: plan != null ? plan() : this.plan,
    failure: failure != null ? failure() : this.failure,
    failureMessage: failureMessage != null
        ? failureMessage()
        : this.failureMessage,
    outboundIndex: outboundIndex ?? this.outboundIndex,
    returnIndex: returnIndex ?? this.returnIndex,
    showingReturn: showingReturn ?? this.showingReturn,
    saveStatus: saveStatus ?? this.saveStatus,
    saveMessage: saveMessage != null ? saveMessage() : this.saveMessage,
  );

  @override
  List<Object?> get props => <Object?>[
    origin,
    followsLocation,
    locationDenied,
    destination,
    kind,
    departure,
    returnAt,
    vehicle,
    vehicleLoaded,
    errors,
    attempted,
    status,
    plan,
    failure,
    failureMessage,
    outboundIndex,
    returnIndex,
    showingReturn,
    saveStatus,
    saveMessage,
  ];
}
