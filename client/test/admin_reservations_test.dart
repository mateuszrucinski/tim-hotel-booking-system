import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:hotel_booking_frontend/data/realtime/hotel_event.dart';
import 'package:hotel_booking_frontend/data/reservations_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<RoomCatalog> openPanel(
  WidgetTester tester,
  Size size, {
  Stream<HotelEvent>? updates,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final catalog = RoomCatalog.demo(DateTime.now());
  await tester.pumpWidget(
    MaterialApp(
      home: Dashboard(DemoAccount.admin, catalog, updates: updates),
      locale: const Locale('pl'),
      supportedLocales: const [Locale('pl')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  );
  await tester.pumpAndSettle();
  await tap(tester, 'Rezerwacje');
  expect(find.text('Rezerwacje · 5'), findsOneWidget);
  return catalog;
}

void expectReservationHeader(WidgetTester tester, String room, String status) {
  final tile = find.byType(ExpansionTile);
  final roomRect = tester.getRect(
    find.descendant(of: tile, matching: find.text(room)),
  );
  final label = find.descendant(of: tile, matching: find.text(status));
  final badge = tester.getRect(
    find.ancestor(of: label, matching: find.byType(Container)).first,
  );
  expect(badge.center.dy, closeTo(roomRect.center.dy, 1));
  expect(badge.left - roomRect.right, closeTo(10, 1));
  final arrow = tester.getCenter(
    find.descendant(of: tile, matching: find.byIcon(Icons.expand_more)),
  );
  expect(arrow.dx, greaterThan(badge.right));
  expect(arrow.dy, closeTo(tester.getCenter(tile).dy, 1));
}

void main() {
  testWidgets('Zmiana z innej sesji zachowuje filtr i rozwinięte szczegóły', (
    tester,
  ) async {
    final events = StreamController<HotelEvent>.broadcast();
    addTearDown(events.close);
    final catalog = await openPanel(
      tester,
      const Size(1280, 800),
      updates: events.stream,
    );
    final booking = catalog.forAdmin(DemoAccount.admin).first;
    await tester.enterText(find.byType(TextField), booking.code);
    await tester.pumpAndSettle();
    await tap(tester, booking.code);
    expect(find.text('Anuluj rezerwację'), findsOneWidget);
    expect(catalog.cancel(booking.owner, booking, DateTime.now()), isTrue);
    events.add(ReservationChanged(booking.code));
    await tester.pumpAndSettle();
    expect(find.text('Rezerwacje · 1'), findsOneWidget);
    expect(find.text('Anulowana'), findsOneWidget);
    expect(find.text('Anuluj rezerwację'), findsNothing);
    expect(find.textContaining('Liczba nocy'), findsOneWidget);
  });

  testWidgets('Telefon – szczegóły i potwierdzenie anulowania pobytu', (
    tester,
  ) async {
    final catalog = await openPanel(tester, const Size(375, 740));
    final booking = catalog.forAdmin(DemoAccount.admin).first;
    await tester.enterText(find.byType(TextField), booking.code);
    await tester.pumpAndSettle();
    expect(find.text(booking.owner), findsOneWidget);
    expectReservationHeader(tester, 'Pokój 102', 'Bieżąca');
    final chevron = find.byIcon(Icons.expand_more);
    await tester.ensureVisible(chevron);
    await tester.pumpAndSettle();
    await tester.tap(chevron);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RotationTransition>(
            find.ancestor(
              of: chevron,
              matching: find.byType(RotationTransition),
            ),
          )
          .turns
          .value,
      0.5,
    );
    expect(find.text('Liczba nocy: 2 · 210 zł / noc'), findsOneWidget);
    expect(find.text('420 zł'), findsOneWidget);
    await tap(tester, 'Anuluj rezerwację');
    await tap(tester, 'Wróć');
    expect(booking.cancelled, isFalse);
    await tap(tester, 'Anuluj rezerwację');
    await tap(tester, 'Tak, anuluj');
    expect(find.text('Anulowana'), findsOneWidget);
    expect(find.text('Anuluj rezerwację'), findsNothing);
    expect(catalog.available(booking.room, booking.stay), isTrue);
    await tap(tester, 'Pokoje');
    await tester.enterText(find.byType(TextField), '102');
    await tester.pumpAndSettle();
    expect(find.text('Dziś wolny'), findsOneWidget);
  });

  testWidgets('Szeroki ekran – filtry, brak wyników i zakończony pobyt', (
    tester,
  ) async {
    await openPanel(tester, const Size(1280, 800));
    await tester.enterText(find.byType(TextField), 'JAN@');
    await tester.pumpAndSettle();
    expect(find.text('Rezerwacje · 2'), findsOneWidget);
    await tap(tester, 'Wszystkie');
    await tap(tester, 'Zakończona');
    expect(
      find.text('Brak rezerwacji spełniających kryteria.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Rezerwacje · 1'), findsOneWidget);
    expectReservationHeader(tester, 'Pokój 301', 'Zakończona');
    await tap(tester, 'HP-1004');
    expect(find.text('Salon • taras z widokiem na góry'), findsOneWidget);
    expect(find.text('Anuluj rezerwację'), findsNothing);
    await tap(tester, 'Wyczyść filtry');
    expect(find.text('Rezerwacje · 5'), findsOneWidget);
    await tap(tester, 'Dni pobytu');
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    final inputs = find.descendant(
      of: find.byType(DateRangePickerDialog),
      matching: find.byType(TextField),
    );
    final dates = MaterialLocalizations.of(tester.element(inputs.first));
    final today = dates.formatCompactDate(DateTime.now());
    await tester.enterText(inputs.first, today);
    await tester.enterText(inputs.last, today);
    await tap(tester, 'Wybierz');
    expect(find.text('Rezerwacje · 2'), findsOneWidget);
    expect(find.text('HP-1001'), findsOneWidget);
    expect(find.text('HP-1003'), findsOneWidget);
    await tap(tester, 'Wyczyść filtry');
    expect(find.text('Rezerwacje · 5'), findsOneWidget);
  });

  testWidgets(
    'Panel API na telefonie ponawia odczyt i odświeża status po konflikcie bez utraty filtrów',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(375, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateUtils.dateOnly(DateTime.now());
      final data = {
        'code': 'HP-8900',
        'roomNumber': 801,
        'roomType': 'DOUBLE',
        'guest': {'name': 'Ewa Wiśniewska', 'email': 'ewa@example.com'},
        'totalPrice': 345.67,
        ...stayDates(Stay(now, DateUtils.addDaysToDate(now, 1))),
        'status': 'ACTIVE',
      };
      var loads = 0;
      final client = MockClient((req) async {
        if (req.method == 'GET') {
          if (++loads == 1) return http.Response('offline', 502);
          return http.Response.bytes(utf8.encode(jsonEncode([data])), 200);
        }
        if (req.url.path.endsWith('/cancel')) {
          data['status'] = 'CHECKED_IN';
          return http.Response.bytes(
            utf8.encode('{"detail":"Gość już się zameldował."}'),
            409,
          );
        }
        data['status'] = 'CHECKED_OUT';
        return http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
      });
      final api = HotelApi(
        Uri.parse('https://hotel.example.com/api/'),
        client,
        () async => 'token',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Dashboard(
            DemoAccount.admin,
            RoomCatalog.demo(now),
            adminReservations: ApiReservationsRepository.admin(api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, 'Rezerwacje');
      expect(find.text('HP-1001'), findsNothing);
      await tap(tester, 'Spróbuj ponownie');
      await tester.enterText(find.byType(TextField), 'wiśniewska');
      await tester.pumpAndSettle();
      expect(find.text('345,67 zł'), findsOneWidget);
      await tap(tester, 'HP-8900');
      expect(find.text('Zamelduj gościa'), findsOneWidget);
      await tap(tester, 'Anuluj rezerwację');
      await tap(tester, 'Tak, anuluj');
      expect(find.text('Gość już się zameldował.'), findsOneWidget);
      expect(find.text('wiśniewska'), findsOneWidget);
      expect(find.text('Zameldowano'), findsOneWidget);
      expect(find.text('Anuluj rezerwację'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(tester, 'Wymelduj gościa');
      await tap(tester, 'Tak, wymelduj');
      expect(find.text('Wymeldowano'), findsOneWidget);
      expect(find.text('Wymelduj gościa'), findsNothing);
      expect(loads, 4);
    },
  );
}
