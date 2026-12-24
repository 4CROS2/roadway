import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:roadway/src/core/entities/measures.dart';

/// Number, money and date formatting for the app's copy, with `intl`.
///
/// The copy is Spanish, so figures and dates follow [locale] (Colombian
/// Spanish: "1.234,5", "24 dic", "3:40 p. m."). Spaces inside a figure, such
/// as before "p. m." or "%", are non-breaking, so a line never splits them.
abstract final class Formatters {
  /// The locale figures and dates are written in.
  static const String locale = 'es_CO';

  /// Shown instead of the locale's own symbol: a bare "$" would read as
  /// pesos.
  static const Map<String, String> _symbols = <String, String>{'USD': r'US$'};

  static bool _datesReady = false;

  /// Loads the locale's month and day names once (synchronously, from the
  /// data bundled with intl).
  static void _ensureDates() {
    if (_datesReady) return;
    initializeDateFormatting(locale);
    _datesReady = true;
  }

  static DateFormat dateFormat(String pattern) {
    _ensureDates();
    return DateFormat(pattern, locale);
  }

  static final NumberFormat _integer = NumberFormat.decimalPattern(locale)
    ..maximumFractionDigits = 0;
  static final NumberFormat _percent = NumberFormat.percentPattern(locale);

  /// "1.234".
  static String integer(num value) => _integer.format(value.round());

  /// "8,4"; [fractionDigits] always shown.
  static String decimal(double value, {int fractionDigits = 1}) =>
      (NumberFormat.decimalPattern(locale)
            ..minimumFractionDigits = fractionDigits
            ..maximumFractionDigits = fractionDigits)
          .format(value);

  /// "79" (no decimals).
  static String kilometers(Kilometers distance) => integer(distance.value);

  /// "$41.200", "US$12,50", "€3,40": the symbol right before the figure.
  static String money(Money amount) {
    final String symbol =
        _symbols[amount.currency] ??
        NumberFormat.simpleCurrency(
          locale: locale,
          name: amount.currency,
        ).currencySymbol;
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

  /// "25 %".
  static String percent(double fraction) => _percent.format(fraction);

  /// "3 p. m."; with [minutes], "3:40 p. m." (local time).
  static String time(DateTime value, {bool minutes = false}) =>
      dateFormat(minutes ? 'h:mm a' : 'h a').format(value.toLocal());

  /// "22°".
  static String degrees(double celsius) => '${celsius.round()}°';

  /// "24 dic"; with [year], "24 dic 2026" (local time).
  static String date(DateTime value, {bool year = false}) =>
      dateFormat(year ? 'd MMM y' : 'd MMM').format(value.toLocal());

  /// "18–22 dic", or "28 nov – 2 dic" across months.
  static String dateRange(DateTime start, DateTime end) {
    final String endText = date(end);
    if (start.year == end.year && start.month == end.month) {
      return '${start.day}–$endText';
    }
    return '${date(start)} – $endText';
  }
}
