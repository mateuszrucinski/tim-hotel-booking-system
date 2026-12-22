import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/data/nbp_exchange_rates.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/currency/price_format.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

const table = '''[{"table":"A","effectiveDate":"2026-01-16","rates":[
  {"code":"EUR","mid":4},{"code":"USD","mid":3.75}
]}]''';

Future<void> tap(WidgetTester tester, String label) async {
  final finder = find.text(label).first;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> chooseCurrency(WidgetTester tester, Currency currency) async {
  await tester.tap(find.byTooltip('Waluta cen'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.widgetWithText(
      CheckedPopupMenuItem<Currency>,
      '${currency.code} · ${currency.label}',
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Telefon – zmiana waluty zachowuje filtry i rezerwuje w PLN', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const account = DemoAccount('Ola', 'ola@example.com', Role.guest);
    final catalog = RoomCatalog.demo(DateTime.now());
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Dashboard(
          account,
          catalog,
          exchangeRates: NbpExchangeRates(
            get: (_) async {
              calls++;
              return http.Response(table, 200);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tap(tester, 'Wszystkie');
    await tap(tester, 'Apartament');
    await chooseCurrency(tester, Currency.eur);
    expect(find.text('Dostępne pokoje · 1'), findsOneWidget);
    expect(find.textContaining('0,00 – 150,00 EUR'), findsOneWidget);
    expect(find.text('120,00 EUR'), findsOneWidget);
    expect(find.text('1 noc × 120,00 EUR'), findsOneWidget);
    await tap(tester, 'Rezerwuj');
    expect(find.textContaining('Orientacyjnie: 120,00 EUR'), findsOneWidget);
    expect(find.textContaining('Kwota rezerwacji: 480 zł'), findsOneWidget);
    await tap(tester, 'Potwierdź');
    expect(catalog.forGuest(account.email).single.totalPrice, 480);
    expect(find.text('Razem: 120,00 EUR'), findsOneWidget);
    await chooseCurrency(tester, Currency.usd);
    expect(find.text('Razem: 128,00 USD'), findsOneWidget);
    await chooseCurrency(tester, Currency.pln);
    expect(find.text('Razem: 480 zł'), findsOneWidget);
    expect(calls, 1);
  });

  testWidgets('Administrator – błąd NBP, ponowienie i szczegóły rezerwacji', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Dashboard(
          DemoAccount.admin,
          RoomCatalog.demo(DateTime.now()),
          exchangeRates: NbpExchangeRates(
            get: (_) async => ++calls == 1
                ? http.Response('offline', 503)
                : http.Response(table, 200),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await chooseCurrency(tester, Currency.eur);
    expect(find.text('Nie udało się pobrać kursu EUR z NBP.'), findsOneWidget);
    expect(find.text('PLN'), findsOneWidget);
    expect(find.text('180 zł / noc'), findsOneWidget);
    await tap(tester, 'Ponów');
    expect(find.text('45,00 EUR / noc'), findsOneWidget);
    await tester.tap(find.byTooltip('Edytuj pokój 101'));
    await tester.pumpAndSettle();
    expect(find.text('Cena za noc (zł)'), findsOneWidget);
    expect(find.text('Około 45,00 EUR'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '200');
    await tester.pumpAndSettle();
    expect(find.text('Około 50,00 EUR'), findsOneWidget);
    await tap(tester, 'Zapisz');
    expect(find.text('50,00 EUR / noc'), findsOneWidget);
    await tap(tester, 'Rezerwacje');
    await tap(tester, 'HP-1001');
    expect(find.text('105,00 EUR'), findsOneWidget);
    expect(find.text('Liczba nocy: 2 · 52,50 EUR / noc'), findsOneWidget);
    expect(calls, 2);
  });
}
