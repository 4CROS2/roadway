/// Distance in kilometres. Zero-cost wrapper so distances never mix with other
/// doubles by accident.
extension type const Kilometers(double value) implements Object {
  static const Kilometers zero = Kilometers(0);

  Kilometers operator +(Kilometers other) => Kilometers(value + other.value);
  Kilometers operator -(Kilometers other) => Kilometers(value - other.value);
  bool operator <=(Kilometers other) => value <= other.value;
  bool operator <(Kilometers other) => value < other.value;
  bool operator >(Kilometers other) => value > other.value;

  /// Fraction of [total] this distance covers, clamped to 0..1.
  double fractionOf(Kilometers total) =>
      total.value <= 0 ? 0 : (value / total.value).clamp(0, 1);
}

/// An amount in the minor unit of an ISO 4217 [currency], so sums stay exact.
final class Money {
  const Money(this.minorUnits, this.currency, {this.fractionDigits = 2});

  /// Builds an amount from whole units (e.g. 318400 COP).
  factory Money.units(num units, String currency, {int fractionDigits = 2}) {
    final int factor = _pow10(fractionDigits);
    return Money(
      (units * factor).round(),
      currency,
      fractionDigits: fractionDigits,
    );
  }

  final int minorUnits;
  final String currency;
  final int fractionDigits;

  double get units => minorUnits / _pow10(fractionDigits);

  Money operator +(Money other) {
    assert(
      other.currency == currency,
      'Cannot add $currency and ${other.currency}',
    );
    return Money(
      minorUnits + other.minorUnits,
      currency,
      fractionDigits: fractionDigits,
    );
  }

  static int _pow10(int exponent) {
    int result = 1;
    for (int i = 0; i < exponent; i++) {
      result *= 10;
    }
    return result;
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorUnits == minorUnits &&
      other.currency == currency &&
      other.fractionDigits == fractionDigits;

  @override
  int get hashCode => Object.hash(minorUnits, currency, fractionDigits);
}
