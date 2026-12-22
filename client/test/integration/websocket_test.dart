import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/data/api_guest_repository.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:hotel_booking_frontend/data/realtime/hotel_event.dart';
import 'package:hotel_booking_frontend/data/realtime/hotel_realtime.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:web_socket/web_socket.dart';

class _LiveBinding extends LiveTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
}

void main() {
  _LiveBinding();
  testWidgets(
    'Rezerwacja u Anny odświeża wyniki Jana, także po przerwie w połączeniu',
    (tester) async {
      final today = DateUtils.dateOnly(DateTime.now());
      final stay = Stay(today, DateUtils.addDaysToDate(today, 1));
      final base = await _serve(stay);
      final client = http.Client();
      addTearDown(client.close);
      Future<String?> annaToken({bool forceRefresh = false}) async =>
          'anna-token';
      Future<String?> janToken({bool forceRefresh = false}) async =>
          'jan-token';
      final anna = ApiGuestRepository(base, client, annaToken);
      final jan = ApiGuestRepository(base, client, janToken);
      final liveAnna = HotelRealtime(base, annaToken);
      late WebSocket socket;
      final liveJan = HotelRealtime(
        base,
        janToken,
        connect: (uri) async {
          return socket = await WebSocket.connect(uri);
        },
      );
      addTearDown(liveAnna.close);
      addTearDown(liveJan.close);
      final annaEvents = <HotelEvent>[];
      final janEvents = <HotelEvent>[];
      liveAnna.events.listen(annaEvents.add);
      liveJan.events.listen(janEvents.add);
      await tester.pumpWidget(
        MaterialApp(
          home: Dashboard(
            DemoAccount.jan,
            RoomCatalog([]),
            guest: jan,
            updates: liveJan.events,
          ),
        ),
      );
      Future<void> waitFor(bool Function() condition) async {
        for (var i = 0; i < 100 && !condition(); i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(condition(), isTrue);
      }

      await waitFor(() => annaEvents.isNotEmpty && janEvents.isNotEmpty);
      expect(annaEvents.first, isA<LiveConnected>());
      expect(janEvents.first, isA<LiveConnected>());
      final room = (await anna.search(
        stay,
        min: 0,
      )).firstWhere((r) => r.number == 101);
      final card = find.text('Jednoosobowy · 101');
      await waitFor(() => card.evaluate().isNotEmpty);
      final booking = await anna.reserve(room, stay);
      await waitFor(
        () =>
            annaEvents.whereType<ReservationChanged>().any(
              (e) => e.code == booking.code,
            ) &&
            janEvents.whereType<AvailabilityChanged>().isNotEmpty &&
            card.evaluate().isEmpty &&
            find.textContaining('Dostępne pokoje ·').evaluate().isNotEmpty,
      );
      await socket.close(1000);
      final offline = find.textContaining('Łączę ponownie');
      await waitFor(() => offline.evaluate().isNotEmpty);
      await anna.change(booking, BookingAction.cancel);
      await waitFor(
        () => card.evaluate().isNotEmpty && offline.evaluate().isEmpty,
      );
      expect(janEvents.whereType<LiveConnected>(), hasLength(2));
      expect(janEvents.whereType<ReservationChanged>(), isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

/// Lokalny serwer HTTP i WebSocket. Obie sesje widzą ten sam pokój.
Future<Uri> _serve(Stay stay) async {
  final server = await io.HttpServer.bind(io.InternetAddress.loopbackIPv4, 0);
  final clients = <String, io.WebSocket>{};
  var taken = false;
  addTearDown(() async {
    for (final socket in clients.values.toList()) {
      await socket.close();
    }
    await server.close(force: true);
  });
  server.listen((request) async {
    if (request.uri.path == '/api/ws') {
      final socket = await io.WebSocketTransformer.upgrade(request);
      await for (final frame in socket) {
        final auth = jsonDecode(frame as String);
        expectSync(auth['type'], 'authenticate');
        clients[auth['token'] as String] = socket;
        socket.add(
          jsonEncode({
            'type': 'authenticated',
            'expiresAt': DateTime.now()
                .toUtc()
                .add(const Duration(minutes: 5))
                .toIso8601String(),
          }),
        );
      }
      clients.removeWhere((_, value) => value == socket);
      return;
    }
    final response = request.response;
    await request.drain<void>();
    if (request.uri.path == '/api/rooms') {
      response.write(
        jsonEncode([
          if (!taken)
            {
              'number': 101,
              'type': 'SINGLE',
              'pricePerNight': 180,
              'description': 'Balkon',
            },
        ]),
      );
    } else {
      expectSync(request.method, 'POST');
      expectSync(request.headers.value('Authorization'), 'Bearer anna-token');
      expectSync(
        request.uri.path,
        anyOf('/api/reservations', '/api/reservations/HP-1/cancel'),
      );
      taken = request.uri.path == '/api/reservations';
      clients['anna-token']!.add('{"type":"reservationChanged","code":"HP-1"}');
      for (final socket in clients.values) {
        socket.add(
          jsonEncode({
            'type': 'availabilityChanged',
            'roomNumber': 101,
            'from': apiDate(stay.start),
            'to': apiDate(stay.end),
          }),
        );
      }
      response.write(
        jsonEncode({
          'code': 'HP-1',
          'guest': {'email': 'anna@example.com'},
          'roomNumber': 101,
          'roomType': 'SINGLE',
          'totalPrice': 180,
          ...stayDates(stay),
          'status': taken ? 'ACTIVE' : 'CANCELLED',
        }),
      );
    }
    await response.close();
  });
  return Uri.parse('http://127.0.0.1:${server.port}/api/');
}
