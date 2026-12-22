import 'dart:convert';

import 'package:http/http.dart' as http;

import '../features/currency/price_format.dart';

class NbpExchangeRates {
  NbpExchangeRates({this.get = http.get, this.now = DateTime.now});

  final Future<http.Response> Function(Uri) get;
  final DateTime Function() now;
  static final _url = Uri.https('api.nbp.pl', '/api/exchangerates/tables/a/', {
    'format': 'json',
  });
  static final _currencies = {
    for (final unit in Currency.values)
      if (unit != Currency.pln) unit.code: unit,
  };
  Map<Currency, PriceFormat> _rates = {};
  DateTime? _expires;

  Future<PriceFormat> forCurrency(Currency currency) async {
    if (currency == Currency.pln) return const PriceFormat.pln();
    final cached = _rates[currency];
    if (cached != null && _expires?.isAfter(now()) == true) return cached;

    // Osobne zapytanie publiczne, bez tokena i danych rezerwacji.
    final response = await get(_url).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw http.ClientException('Błąd pobierania kursów NBP', _url);
    }
    final rates = _parseTable(jsonDecode(utf8.decode(response.bodyBytes)));
    final selected = rates[currency];
    if (selected == null) throw const FormatException('Brak kursu NBP');
    _rates = rates;
    _expires = now().add(const Duration(hours: 1));
    return selected;
  }

  Map<Currency, PriceFormat> _parseTable(Object? data) {
    if (data case [
      {
        'table': 'A',
        'effectiveDate': final String date,
        'rates': final List rows,
      },
    ]) {
      final published = DateTime.parse(date);
      final rates = <Currency, PriceFormat>{};
      for (final row in rows) {
        if (row case {'code': final String code, 'mid': final num mid}) {
          final unit = _currencies[code];
          if (unit == null || !mid.isFinite || mid < 0.0001) continue;
          rates[unit] = PriceFormat.foreign(unit, mid.toDouble(), published);
        }
      }
      return rates;
    }
    throw const FormatException('Nieprawidłowa tabela NBP');
  }
}
