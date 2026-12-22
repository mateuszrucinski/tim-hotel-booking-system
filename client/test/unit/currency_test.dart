import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/nbp_exchange_rates.dart';
import 'package:hotel_booking_frontend/features/currency/price_format.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response table({Object? euro = 4.25}) => http.Response(
  jsonEncode([
    {
      'table': 'A',
      'effectiveDate': '2026-01-16',
      'rates': [
        {'code': 'USD', 'mid': 3.75},
        {'code': 'EUR', 'mid': euro},
        {'code': 'GBP', 'mid': 5},
        {'code': 'CHF', 'mid': 4.5555},
      ],
    },
  ]),
  200,
);

void main() {
  test('PLN działa bez sieci i zachowuje dotychczasowy zapis kwot', () async {
    final rates = NbpExchangeRates(get: (_) => fail('Niepotrzebne żądanie'));
    final prices = await rates.forCurrency(Currency.pln);
    expect(prices.format(180), '180 zł');
    expect(prices.format(180.5), '180,50 zł');
    expect(prices.range(0, 600), '0 – 600 zł');
  });

  test('Wspólna tabela NBP bez tokena, ponowny odczyt po godzinie', () async {
    var time = DateTime(2026, 1, 17);
    var calls = 0;
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(
        request.url.toString(),
        'https://api.nbp.pl/api/exchangerates/tables/a/?format=json',
      );
      expect(request.headers, isNot(contains('Authorization')));
      return table(euro: ++calls == 1 ? 4.25 : 4);
    });
    final rates = NbpExchangeRates(get: client.get, now: () => time);
    final prices = await rates.forCurrency(Currency.eur);
    expect(prices.date, DateTime(2026, 1, 16));
    expect(prices.range(85, 170), '20,00 – 40,00 EUR');
    expect(prices.format(180.5), '42,47 EUR');
    expect((await rates.forCurrency(Currency.usd)).format(180), '48,00 USD');
    expect((await rates.forCurrency(Currency.chf)).format(180), '39,51 CHF');
    time = time.add(const Duration(minutes: 59));
    expect((await rates.forCurrency(Currency.gbp)).format(180), '36,00 GBP');
    expect(calls, 1);
    time = time.add(const Duration(minutes: 1));
    expect((await rates.forCurrency(Currency.eur)).format(180), '45,00 EUR');
    expect(calls, 2);
  });

  test('Zaokrąglenie dotyczy całej kwoty, również na granicy pół centa', () {
    final prices = PriceFormat.foreign(Currency.eur, 4, DateTime(2026));
    expect(prices.format(4.02), '1,01 EUR');
    expect(prices.format(8.04), '2,01 EUR');
  });

  test(
    'Błąd HTTP, wadliwy JSON i brak kursu pozwalają ponowić pobranie',
    () async {
      final responses = [
        http.Response('offline', 503),
        http.Response('<html>', 200),
        http.Response('[]', 200),
        table(euro: null),
        table(euro: '4.20'),
        table(euro: 0),
        table(euro: -4),
        table(),
      ];
      final rates = NbpExchangeRates(get: (_) async => responses.removeAt(0));
      await expectLater(
        rates.forCurrency(Currency.eur),
        throwsA(isA<http.ClientException>()),
      );
      while (responses.length > 1) {
        await expectLater(
          rates.forCurrency(Currency.eur),
          throwsFormatException,
        );
      }
      expect((await rates.forCurrency(Currency.eur)).format(85), '20,00 EUR');
    },
  );
}
