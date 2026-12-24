import 'package:roadway/src/core/entities/measures.dart';

/// Number and date formatting for the app's Spanish copy. Kept dependency-free
/// for now; swap for `intl` when the app adds other locales.
abstract final class Formatters {
  static const String _group = '.';
  static const String _decimal = ',';

  static const Map<String, String> _currencySymbols = <String, String>{
    'COP': r'$',
    'MXN': r'$',
    'ARS': r'$',
    'CLP': r'$',
    'USD': r'US$',
    'EUR': '€',
    'GBP': '£',
  };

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

  static String integer(num value) {
    final String digits = value.round().abs().toString();
    final StringBuffer buffer = StringBuffer(value < 0 ? '-' : '');
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(_group);
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String decimal(double value, {int fractionDigits = 1}) {
    final String fixed = value.toStringAsFixed(fractionDigits);
    final List<String> parts = fixed.split('.');
    final String whole = integer(int.parse(parts.first));
    return parts.length == 1 ? whole : '$whole$_decimal${parts.last}';
  }

  static String kilometers(Kilometers distance) => integer(distance.value);

  static String money(Money amount) {
    final String symbol =
        _currencySymbols[amount.currency] ?? '${amount.currency} ';
    final String value = amount.fractionDigits == 0
        ? integer(amount.units)
        : decimal(amount.units, fractionDigits: amount.fractionDigits);
    return '$symbol$value';
  }

  /// "45 min", "5 h", "5 h 30 min".
  static String duration(Duration value) {
    final int hours = value.inHours;
    final int minutes = value.inMinutes.remainder(60);
    if (hours == 0) return '$minutes min';
    return minutes == 0 ? '$hours h' : '$hours h $minutes min';
  }

  static String percent(double fraction) => '${(fraction * 100).round()} %';

  /// "3 p. m."; with [minutes], "3:40 p. m." (local time).
  static String time(DateTime value, {bool minutes = false}) {
    final DateTime local = value.toLocal();
    final int hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final String suffix = local.hour < 12 ? 'a. m.' : 'p. m.';
    if (!minutes) return '$hour $suffix';
    return '$hour:${local.minute.toString().padLeft(2, '0')} $suffix';
  }

  /// "22°".
  static String degrees(double celsius) => '${celsius.round()}°';

  /// "24 dic"; with [year], "24 dic 2026" (local time).
  static String date(DateTime value, {bool year = false}) {
    final DateTime local = value.toLocal();
    final String day = '${local.day} ${_months[local.month - 1]}';
    return year ? '$day ${local.year}' : day;
  }

  /// "18–22 dic", or "28 nov – 2 dic" across months.
  static String dateRange(DateTime start, DateTime end) {
    final String endText = '${end.day} ${_months[end.month - 1]}';
    if (start.year == end.year && start.month == end.month) {
      return '${start.day}–$endText';
    }
    return '${start.day} ${_months[start.month - 1]} – $endText';
  }
}
