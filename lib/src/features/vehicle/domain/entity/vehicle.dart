import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';

enum EnergySource { gasoline, diesel, electric, hybrid }

/// The traveller's vehicle. Every plan is computed from its range and
/// consumption, not from a generic car.
final class Vehicle extends Equatable {
  const Vehicle({
    required this.make,
    required this.model,
    required this.year,
    required this.energy,
    required this.range,
    required this.capacity,
    required this.efficiency,
    required this.paintArgb,
  });

  final String make;
  final String model;
  final int year;
  final EnergySource energy;

  /// Distance on a full tank or charge.
  final Kilometers range;

  /// Tank litres, or battery kWh for electric vehicles.
  final double capacity;

  /// Kilometres per litre, or per kWh for electric vehicles.
  final double efficiency;

  /// Body color, drawn by the vehicle shader.
  final int paintArgb;

  String get name => '$make $model';

  @override
  List<Object?> get props => <Object?>[
    make,
    model,
    year,
    energy,
    range,
    capacity,
    efficiency,
    paintArgb,
  ];
}
