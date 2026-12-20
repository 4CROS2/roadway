import 'package:material_ui/material_ui.dart' show Color;
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

extension StopKindLabels on StopKind {
  String get label => switch (this) {
    StopKind.refuel => 'Tanquear',
    StopKind.recharge => 'Cargar',
    StopKind.lodging => 'Hotel',
    StopKind.meal => 'Comida',
    StopKind.place => 'Visita',
    StopKind.destination => 'Destino',
  };

  AppGlyph get glyph => switch (this) {
    StopKind.refuel => AppGlyph.fuel,
    StopKind.recharge => AppGlyph.evCharging,
    StopKind.lodging => AppGlyph.lodging,
    StopKind.meal => AppGlyph.meal,
    StopKind.place => AppGlyph.place,
    StopKind.destination => AppGlyph.destination,
  };

  Color color(RoadwayPalette palette) => switch (this) {
    StopKind.refuel => palette.fuel,
    StopKind.recharge => palette.charging,
    StopKind.lodging => palette.lodging,
    StopKind.meal || StopKind.place => palette.places,
    StopKind.destination => palette.routes,
  };
}

extension PlaceCategoryLabels on PlaceCategory {
  String get label => switch (this) {
    PlaceCategory.routes => 'Rutas',
    PlaceCategory.lodging => 'Hospedajes',
    PlaceCategory.fuel => 'Gasolina',
    PlaceCategory.evCharging => 'Electrolinera',
    PlaceCategory.places => 'Lugares',
  };

  AppGlyph get glyph => switch (this) {
    PlaceCategory.routes => AppGlyph.routes,
    PlaceCategory.lodging => AppGlyph.lodging,
    PlaceCategory.fuel => AppGlyph.fuel,
    PlaceCategory.evCharging => AppGlyph.evCharging,
    PlaceCategory.places => AppGlyph.place,
  };

  Color color(RoadwayPalette palette) => switch (this) {
    PlaceCategory.routes => palette.routes,
    PlaceCategory.lodging => palette.lodging,
    PlaceCategory.fuel => palette.fuel,
    PlaceCategory.evCharging => palette.charging,
    PlaceCategory.places => palette.places,
  };
}

extension EnergySourceLabels on EnergySource {
  String get label => switch (this) {
    EnergySource.gasoline => 'Gasolina',
    EnergySource.diesel => 'Diésel',
    EnergySource.electric => 'Eléctrico',
    EnergySource.hybrid => 'Híbrido',
  };

  /// Unit of the tank or battery capacity.
  String get capacityUnit => this == EnergySource.electric ? 'kWh' : 'L';

  /// Unit of the efficiency figure.
  String get efficiencyUnit =>
      this == EnergySource.electric ? 'km/kWh' : 'km/L';
}
