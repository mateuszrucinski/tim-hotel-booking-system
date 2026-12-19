import 'dart:convert';

import 'package:hotel_booking_frontend/data/admin_users_repository.dart';
import 'package:hotel_booking_frontend/data/reservations_repository.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:hotel_booking_frontend/main.dart';
import 'package:material_ui/material_ui.dart';

Future<void> tap(WidgetTester tester, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Telefon – filtry kont i przejście do rezerwacji gościa', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Dashboard(DemoAccount.admin, RoomCatalog.demo(DateTime.now())),
      ),
    );
    await tap(tester, find.text('Użytkownicy'));
    expect(find.text('Użytkownicy · 3'), findsOneWidget);
    await tap(tester, find.text('Wszystkie'));
    await tap(tester, find.text('Administrator').last);
    expect(find.text('Użytkownicy · 1'), findsOneWidget);
    expect(find.text('admin@example.com'), findsOneWidget);
    expect(find.text('Zobacz rezerwacje'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Jan');
    await tester.pumpAndSettle();
    expect(
      find.text('Brak użytkowników spełniających kryteria.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Wyczyść filtry'));
    expect(find.text('Użytkownicy · 3'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'NOWAK');
    await tester.pumpAndSettle();
    expect(find.text('Jan Nowak'), findsOneWidget);
    await tap(tester, find.text('Zobacz rezerwacje'));
    expect(find.text('Rezerwacje · 2'), findsOneWidget);
    final search = find.byType(TextField);
    expect(
      tester.widget<TextField>(search).controller!.text,
      'jan@example.com',
    );
    expect(find.text('anna@example.com'), findsNothing);
    await tester.enterText(search, 'anna');
    await tester.pumpAndSettle();
    expect(find.text('Rezerwacje · 3'), findsOneWidget);
    expect(find.text('jan@example.com'), findsNothing);
    await tap(tester, find.text('Wyczyść filtry'));
    expect(find.text('Rezerwacje · 5'), findsOneWidget);
    expect(find.text('anna@example.com'), findsWidgets);
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
  });

  testWidgets(
    'Szeroki ekran – nowe konto widoczne po zalogowaniu administratora',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const HotelApp());
      await tap(tester, find.textContaining('Zarejestruj się'));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'Ola Kot');
      await tester.enterText(fields.at(1), 'ola@example.com');
      await tester.enterText(fields.at(2), 'test1234');
      await tester.enterText(fields.last, 'test1234');
      await tap(tester, find.text('Utwórz konto'));
      await tester.enterText(fields.first, 'admin@example.com');
      await tester.enterText(fields.last, 'demo123');
      await tap(tester, find.text('Zaloguj się'));
      await tap(tester, find.text('Użytkownicy'));
      expect(find.text('Użytkownicy · 4'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'OLA@');
      await tester.pumpAndSettle();
      expect(find.text('Ola Kot'), findsOneWidget);
      expect(find.text('ola@example.com'), findsOneWidget);
      expect(find.text('Gość'), findsOneWidget);
      expect(find.text('test1234'), findsNothing);
      await tap(tester, find.text('Zobacz rezerwacje'));
      expect(find.text('Rezerwacje · 0'), findsOneWidget);
      final search = find.byType(TextField);
      expect(
        tester.widget<TextField>(search).controller!.text,
        'ola@example.com',
      );
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      expect(find.text('Rezerwacje · 5'), findsOneWidget);
      await tap(tester, find.text('Użytkownicy'));
      await tap(tester, find.text('Rezerwacje'));
      expect(find.text('Rezerwacje · 5'), findsOneWidget);
    },
  );

  testWidgets('API – ponowienie, odświeżenie i rezerwacje po zmianie adresu', (
    tester,
  ) async {
    int reads = 0;
    const booking = {
      'checkIn': '2027-01-01',
      'checkOut': '2027-01-03',
      'roomNumber': 101,
      'roomType': 'SINGLE',
      'totalPrice': 500,
      'status': 'ACTIVE',
    };
    final client = MockClient((request) async {
      if (request.url.path == '/api/admin/users') {
        if (++reads == 1) return http.Response('', 503);
        return http.Response(
          jsonEncode([
            {
              'id': 'guest-4',
              'email': 'ola@example.com',
              'name': 'Ola Kot',
              'role': 'GUEST',
              'enabled': false,
            },
            {
              'id': 'guest-5',
              'email': 'test@example.com',
              'name': 'Test',
              'role': 'GUEST',
              'enabled': true,
            },
          ]),
          200,
        );
      }
      return http.Response(
        jsonEncode([
          {
            ...booking,
            'code': 'HP-1234',
            'guest': {'id': 'guest-4', 'email': 'old@example.com'},
          },
          {
            ...booking,
            'code': 'HP-9876',
            'guest': {'id': 'guest-5', 'email': 'ola@example.com'},
          },
        ]),
        200,
      );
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
          RoomCatalog.demo(DateTime.now()),
          adminUsers: ApiAdminUsersRepository(api),
          adminReservations: ApiReservationsRepository.admin(api),
        ),
      ),
    );
    await tap(tester, find.text('Użytkownicy'));
    expect(find.text('Anna Kowalska'), findsNothing);
    await tap(tester, find.text('Spróbuj ponownie'));
    await tester.enterText(find.byType(TextField), 'ola');
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Odśwież użytkowników'));
    expect(reads, 3);
    expect(find.text('Użytkownicy · 1'), findsOneWidget);
    expect(find.text('Konto wyłączone'), findsOneWidget);
    await tap(tester, find.text('Zobacz rezerwacje'));
    expect(find.text('Rezerwacje · 1'), findsOneWidget);
    expect(find.text('old@example.com'), findsOneWidget);
    await tap(tester, find.text('Wyczyść filtry'));
    expect(find.text('Rezerwacje · 2'), findsOneWidget);
  });
}
