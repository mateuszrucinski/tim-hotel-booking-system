enum Currency {
  pln('Złoty polski'),
  eur('Euro'),
  usd('Dolar amerykański'),
  gbp('Funt brytyjski'),
  chf('Frank szwajcarski');

  const Currency(this.label);
  final String label;
  String get code => name.toUpperCase();
}

/// Wszystkie kwoty wejściowe, w tym koszt całego pobytu, są w PLN.
class PriceFormat {
  const PriceFormat.pln()
    : currency = Currency.pln,
      plnPerUnit = 1,
      date = null;

  const PriceFormat.foreign(this.currency, this.plnPerUnit, DateTime this.date)
    : assert(currency != Currency.pln && plnPerUnit > 0);

  final Currency currency;
  final double plnPerUnit;
  final DateTime? date;

  String _number(num amount) {
    if (currency == Currency.pln) {
      return amount
          .toStringAsFixed(amount == amount.round() ? 0 : 2)
          .replaceAll('.', ',');
    }
    // Dla tych walut NBP podaje kurs z dokładnością do 0,0001 zł.
    // Wynik zaokrąglamy raz, do dwóch miejsc po przecinku.
    final grosze = (amount * 100).round();
    final rate = (plnPerUnit * 10000).round();
    final cents = (grosze * 10000 + rate ~/ 2) ~/ rate;
    return (cents / 100).toStringAsFixed(2).replaceAll('.', ',');
  }

  String format(num amount) {
    final unit = currency == Currency.pln ? 'zł' : currency.code;
    return '${_number(amount)} $unit';
  }

  String range(int min, int max) => '${_number(min)} – ${format(max)}';
}

String pln(num amount) => const PriceFormat.pln().format(amount);
