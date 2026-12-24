import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';

/// Date and figure wording of the planner, in Spanish.
abstract final class PlannerFormat {
  static const List<String> _weekdays = <String>[
    'lun',
    'mar',
    'mié',
    'jue',
    'vie',
    'sáb',
    'dom',
  ];

  static const List<String> _months = <String>[
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sept',
    'oct',
    'nov',
    'dic',
  ];

  /// "mar 24 dic".
  static String day(DateTime value) {
    final DateTime local = value.toLocal();
    return '${_weekdays[local.weekday - 1]} ${local.day} '
        '${_months[local.month - 1]}';
  }

  /// "mar 24 dic · 8:00 a. m."; "Hoy · …" and "Mañana · …" when close.
  static String dateTime(DateTime value, {required DateTime now}) {
    final DateTime local = value.toLocal();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final int days = DateTime(
      local.year,
      local.month,
      local.day,
    ).difference(today).inDays;
    final String date = switch (days) {
      0 => 'Hoy',
      1 => 'Mañana',
      _ => day(local),
    };
    return '$date · ${Formatters.time(local, minutes: true)}';
  }

  /// "79 km", "8,4 km" under ten.
  static String distance(double kilometers) => kilometers < 10
      ? '${Formatters.decimal(kilometers)} km'
      : '${Formatters.integer(kilometers)} km';

  /// "5,1 L", "18,2 kWh".
  static String energy(EnergyUse energy) =>
      '${Formatters.decimal(energy.amount)} ${energy.unit}';

  /// "1 parada para tanquear", "2 paradas para cargar".
  static String stops(EnergyUse energy) {
    final String what = energy.electric ? 'cargar' : 'tanquear';
    return energy.stops == 1
        ? '1 parada para $what'
        : '${energy.stops} paradas para $what';
  }
}
