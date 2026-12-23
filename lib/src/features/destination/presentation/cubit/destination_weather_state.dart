part of 'destination_weather_cubit.dart';

enum DestinationWeatherStatus { loading, ready, unavailable }

final class DestinationWeatherState extends Equatable {
  const DestinationWeatherState({
    this.status = DestinationWeatherStatus.loading,
    this.report,
    this.arrival,
    this.atArrival,
  });

  final DestinationWeatherStatus status;

  /// The latest forecast; kept when a refresh fails.
  final WeatherReport? report;

  /// When the traveller would get there leaving now.
  final DateTime? arrival;

  /// The forecast for [arrival], when the report reaches that far.
  final HourlyForecast? atArrival;

  DestinationWeatherState copyWith({
    DestinationWeatherStatus? status,
    WeatherReport? report,
    DateTime? arrival,
    ValueGetter<HourlyForecast?>? atArrival,
  }) => DestinationWeatherState(
    status: status ?? this.status,
    report: report ?? this.report,
    arrival: arrival ?? this.arrival,
    atArrival: atArrival != null ? atArrival() : this.atArrival,
  );

  @override
  List<Object?> get props => <Object?>[status, report, arrival, atArrival];
}
