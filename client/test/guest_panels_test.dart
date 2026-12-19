import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/data/api_guest_repository.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const room = {
  'number': 801,
  'pricePerNight': 830.50,
  'type': 'SUITE',
  'description': 'Taras',
};

Future<void> showGuest(WidgetTester tester, MockClient client) async {
  final api = ApiGuestRepository(
    Uri.parse('https://hotel.example.com/api/'),
    client,
    () async => 'token',
  );
  await tester.pumpWidget(
    MaterialApp(
      home: Dashboard(
        DemoAccount.anna,
        RoomCatalog.demo(DateTime.now()),
        guest: api,
      ),
    ),
  );
  await tester.pump();
}

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Błąd API i ponowienie w obu panelach bez danych demo', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final paths = <String>{};
    await showGuest(
      tester,
      MockClient((request) async {
        if (paths.add(request.url.path)) return http.Response('offline', 502);
        return http.Response(
          request.url.path.endsWith('/rooms') ? jsonEncode([room]) : '[]',
          200,
        );
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rezerwuj'), findsNothing);
    await tap(tester, 'Spróbuj ponownie');
    expect(find.text('Apartament · 801'), findsOneWidget);
    expect(find.text('830,50 zł'), findsOneWidget);
    await tap(tester, 'Moje rezerwacje');
    expect(find.textContaining('HP-'), findsNothing);
    await tap(tester, 'Spróbuj ponownie');
    expect(find.text('Nie masz jeszcze rezerwacji.'), findsOneWidget);
  });

  testWidgets('Konflikt odświeża dostępność i zachowuje filtry', (
    tester,
  ) async {
    var reserved = false;
    final searches = <Map<String, String>>[];
    await showGuest(
      tester,
      MockClient((req) async {
        if (req.method == 'POST') {
          reserved = true;
          return http.Response.bytes(
            utf8.encode('{"detail":"Pokój jest już zajęty."}'),
            409,
          );
        }
        searches.add(req.url.queryParameters);
        return http.Response(reserved ? '[]' : jsonEncode([room]), 200);
      }),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'Wszystkie');
    await tap(tester, 'Apartament');
    await tap(tester, 'Rezerwuj');
    await tap(tester, 'Potwierdź');
    expect(searches.last['type'], 'SUITE');
    expect(searches.last, searches[1]);
    expect(find.text('Dostępne pokoje · 0'), findsOneWidget);
    expect(find.text('Pokój jest już zajęty.'), findsOneWidget);
  });

  testWidgets('Opóźniona odpowiedź nie nadpisuje nowszych wyników', (
    tester,
  ) async {
    final old = Completer<http.Response>();
    var loads = 0;
    await showGuest(
      tester,
      MockClient((req) async {
        if (++loads == 1) return old.future;
        return http.Response(jsonEncode([room]), 200);
      }),
    );
    await tester.tap(find.byTooltip('Odśwież'));
    await tester.pumpAndSettle();
    expect(find.text('Apartament · 801'), findsOneWidget);
    old.complete(http.Response('[]', 200));
    await tester.pumpAndSettle();
    expect(find.text('Apartament · 801'), findsOneWidget);
  });
}
