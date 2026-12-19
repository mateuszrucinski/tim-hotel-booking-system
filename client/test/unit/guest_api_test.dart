import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/app/config.dart';
import 'package:hotel_booking_frontend/data/api_guest_repository.dart';
import 'package:hotel_booking_frontend/data/guest_repository.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final base = Uri.parse('https://hotel.example.com/api/');
  final stay = Stay(DateTime(2027, 3, 27), DateTime(2027, 3, 30));
  const room = Room(455, RoomType.doubleRoom, 150.15, 'Łóżko i stół');
  final booking = {
    'code': 'HP-455',
    'guest': {'email': 'jan@example.com'},
    'roomNumber': 455,
    'roomType': 'DOUBLE',
    'checkIn': '2027-03-27',
    'checkOut': '2027-03-30',
    'totalPrice': 450.45,
    'status': 'ACTIVE',
  };
  http.Response json(Object value, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(value)), status);

  test('Adres API działa za nginx i przy bezpośrednim połączeniu', () {
    for (final url in ['/api', '/api/', base.toString()]) {
      final config = AppConfig.parse(
        authMode: 'keycloak',
        issuer: '/auth/realms/hotel',
        clientId: 'hotel-frontend',
        base: base.resolve('/start'),
        apiBase: url,
      );
      expect(config.apiBase, base);
    }
  });

  test(
    'Daty, typ, obie ceny i aktualny token trafiają do wyszukiwarki',
    () async {
      var count = 0;
      final api = ApiGuestRepository(
        base,
        MockClient((req) async {
          expect(req.method, 'GET');
          expect(req.url.path, '/api/rooms');
          expect(req.headers['Authorization'], 'Bearer token$count');
          expect(req.url.queryParameters, {
            'checkIn': '2027-03-27',
            'checkOut': '2027-03-30',
            'minPrice': '120',
            if (count == 1) ...{'type': 'DOUBLE', 'maxPrice': '190'},
          });
          return json([
            {
              'number': 455,
              'type': 'DOUBLE',
              'pricePerNight': 150.15,
              'description': room.description,
            },
          ]);
        }),
        () async => 'token${++count}',
      );
      final result = (await api.search(
        stay,
        type: room.type,
        min: 120,
        max: 190,
      )).single;
      expect(result.description, room.description);
      expect(result.type, room.type);
      expect(pln(result.total(stay)), '450,45 zł');
      await api.search(stay, min: 120);
      expect(count, 2);
    },
  );

  test(
    'Tworzenie i lista korzystają z tożsamości z tokena i kwoty serwera',
    () async {
      final requests = <http.Request>[];
      final api = ApiGuestRepository(
        base,
        MockClient((req) async {
          requests.add(req);
          return req.method == 'POST' ? json(booking, 201) : json([booking]);
        }),
        () async => 'abc',
      );
      final created = await api.reserve(
        const Room(455, RoomType.doubleRoom, 200, ''),
        stay,
      );
      expect(created.code, 'HP-455');
      expect(created.totalPrice, 450.45);
      expect(created.status, BookingStatus.active);
      expect((await api.bookings()).single.owner, 'jan@example.com');
      expect(requests.map((r) => r.method), ['POST', 'GET']);
      for (final req in requests) {
        expect(req.headers['Authorization'], 'Bearer abc');
        expect(req.url, base.resolve('reservations'));
      }
      expect(
        requests.first.headers['Content-Type'],
        startsWith('application/json'),
      );
      expect(jsonDecode(requests.first.body), {
        'checkIn': '2027-03-27',
        'checkOut': '2027-03-30',
        'roomNumber': 455,
      });
    },
  );

  test(
    'Zmiany rezerwacji używają kodu i statusu zwróconego przez API',
    () async {
      final paths = <String>[];
      final api = ApiGuestRepository(
        base,
        MockClient((req) async {
          paths.add('${req.method} ${req.url.path}');
          final status = switch (req.url.pathSegments.last) {
            'check-in' => 'CHECKED_IN',
            'check-out' => 'CHECKED_OUT',
            _ => 'CANCELLED',
          };
          return json({...booking, 'status': status});
        }),
        () async => 'abc',
      );
      final active = Reservation('HP-455', 'jan@example.com', room, stay);
      final current = await api.change(active, BookingAction.checkIn);
      expect(current.status, BookingStatus.checkedIn);
      final ended = await api.change(current, BookingAction.checkOut);
      expect(ended.period(stay.start), Period.history);
      expect(ended.status, BookingStatus.checkedOut);
      expect(
        (await api.change(active, BookingAction.cancel)).cancelled,
        isTrue,
      );
      expect(paths, [
        'POST /api/reservations/HP-455/check-in',
        'POST /api/reservations/HP-455/check-out',
        'POST /api/reservations/HP-455/cancel',
      ]);
    },
  );

  test(
    'Brak sesji zatrzymuje żądanie, błędy API nie podstawiają danych demo',
    () async {
      var calls = 0;
      String? token;
      final api = ApiGuestRepository(
        base,
        MockClient((req) async {
          calls++;
          return switch (calls) {
            1 => json({'detail': 'Termin zajęty.'}, 409),
            2 => http.Response('Forbidden', 403),
            3 => http.Response('Unauthorized', 401),
            4 => http.Response('bad gateway', 502),
            5 => json([
              {'status': '???'},
            ]),
            _ => throw http.ClientException('offline'),
          };
        }),
        () async => token,
      );
      await expectLater(
        api.bookings(),
        throwsA(isA<GuestException>().having((e) => e.status, 'status', 401)),
      );
      expect(calls, 0);
      token = 'abc';
      await expectLater(
        api.reserve(room, stay),
        throwsA(
          isA<GuestException>()
              .having((e) => e.message, 'opis', 'Termin zajęty.')
              .having((e) => e.status, 'status', 409),
        ),
      );
      for (final code in [403, 401, 502, null, null]) {
        await expectLater(
          api.bookings(),
          throwsA(
            isA<GuestException>().having((e) => e.status, 'status', code),
          ),
        );
      }
    },
  );

  test(
    'Meldunek w trakcie pobytu, wcześniejszy wyjazd i zwolnienie pokoju w demo',
    () {
      final catalog = RoomCatalog([room]);
      final item = catalog.reserve('jan', room, stay)!;
      final yesterday = DateTime(2027, 3, 26);
      expect(item.allows(BookingAction.checkIn, yesterday), isFalse);
      expect(item.allows(BookingAction.checkIn, stay.end), isFalse);
      expect(
        catalog.change('jan', item, BookingAction.checkOut, stay.start),
        isFalse,
      );
      expect(
        catalog.change('anna', item, BookingAction.checkIn, stay.start),
        isFalse,
      );
      expect(
        catalog.change('jan', item, BookingAction.checkIn, stay.start),
        isTrue,
      );
      expect(catalog.cancel('jan', item, stay.start), isFalse);
      expect(catalog.available(room, stay), isFalse);
      expect(
        catalog.change('jan', item, BookingAction.checkOut, stay.start),
        isTrue,
      );
      expect(item.period(stay.start), Period.history);
      expect(catalog.available(room, stay), isTrue);
    },
  );
}
