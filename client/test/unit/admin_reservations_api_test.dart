import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:hotel_booking_frontend/data/reservations_repository.dart';
import 'package:hotel_booking_frontend/features/admin/reservation_filters.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final today = DateTime(2027, 3, 10);
  const data = {
    'code': 'HP-7000',
    'guest': {'email': 'ewa@example.com', 'name': 'Ewa Łącka'},
    'roomNumber': 720,
    'roomType': 'SUITE',
    'checkIn': '2027-03-10',
    'checkOut': '2027-03-12',
    'totalPrice': 821.98,
    'status': 'ACTIVE',
  };
  final requests = <http.Request>[];
  late ApiReservationsRepository repository;
  late http.Response response;

  http.Response json(Object value, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(value)), status);

  setUp(() {
    requests.clear();
    final client = MockClient((req) async {
      requests.add(req);
      return response;
    });
    repository = ApiReservationsRepository.admin(
      HotelApi(
        Uri.parse('https://hotel.example.com/api/'),
        client,
        () async => 'token',
      ),
    );
  });

  test(
    'Administrator widzi różnych gości i kwoty ustalone podczas rezerwacji',
    () async {
      response = json([
        data,
        {
          ...data,
          'code': 'HP-7001',
          'guest': {'email': 'jan@example.com'},
          'status': 'CHECKED_IN',
        },
      ]);
      final list = await repository.bookings();
      expect(requests.single.method, 'GET');
      expect(requests.single.url.path, '/api/admin/reservations');
      expect(requests.single.headers['Authorization'], 'Bearer token');
      expect(list.map((b) => b.owner), ['ewa@example.com', 'jan@example.com']);
      final found = filterReservations(
        list,
        today: today,
        query: ' ŁĄCKA ',
      ).single;
      expect(found.guestName, 'Ewa Łącka');
      expect(pln(found.totalPrice), '821,98 zł');
      expect(pln(found.room.price), '410,99 zł');
      expect(
        filterReservations(list, today: today, guestEmail: 'EWA@example.com'),
        [found],
      );
      expect(
        filterReservations(
          list,
          today: today,
          status: ReservationStatus.checkedIn,
        ),
        [list.last],
      );
    },
  );

  test(
    'Wspólne operacje pobytu używają kodu rezerwacji i tokena administratora',
    () async {
      final active = reservationFromApi(data);
      response = json({...data, 'status': 'CHECKED_IN'});
      final current = await repository.change(active, BookingAction.checkIn);
      expect(current.allows(BookingAction.cancel, today), isFalse);
      expect(current.allows(BookingAction.checkOut, today), isTrue);
      response = json({...data, 'status': 'CHECKED_OUT'});
      final done = await repository.change(current, BookingAction.checkOut);
      expect(ReservationStatus.of(done, today), ReservationStatus.checkedOut);
      expect(BookingAction.values.where((a) => done.allows(a, today)), isEmpty);
      response = json({...data, 'status': 'CANCELLED'});
      final cancelled = await repository.change(active, BookingAction.cancel);
      expect(cancelled.cancelled, isTrue);
      expect(requests.map((r) => '${r.method} ${r.url.path}'), [
        'POST /api/reservations/HP-7000/check-in',
        'POST /api/reservations/HP-7000/check-out',
        'POST /api/reservations/HP-7000/cancel',
      ]);
      for (final req in requests) {
        expect(req.headers['Authorization'], 'Bearer token');
        expect(req.body, isEmpty);
      }
    },
  );

  test('Odmowa dostępu i konflikt nie zmieniają danych rezerwacji', () async {
    response = http.Response('', 403);
    await expectLater(
      repository.bookings(),
      throwsA(isA<HotelException>().having((e) => e.status, 'status', 403)),
    );
    response = json({'detail': 'Gość jest już zameldowany.'}, 409);
    final active = reservationFromApi(data);
    await expectLater(
      repository.change(active, BookingAction.cancel),
      throwsA(
        isA<HotelException>().having(
          (e) => e.message,
          'opis',
          'Gość jest już zameldowany.',
        ),
      ),
    );
    expect(active.status, BookingStatus.active);
  });

  test(
    'Demo pozwala administratorowi obsłużyć pobyt innego użytkownika',
    () async {
      final catalog = RoomCatalog.demo(DateTime.now());
      final admin = DemoAdminReservationsRepository(catalog, DemoAccount.admin);
      final other = DemoAdminReservationsRepository(catalog, DemoAccount.jan);
      final item = (await admin.bookings()).first;
      expect(await other.bookings(), isEmpty);
      await expectLater(
        other.change(item, BookingAction.checkIn),
        throwsA(isA<HotelException>()),
      );
      await admin.change(item, BookingAction.checkIn);
      expect(item.status, BookingStatus.checkedIn);
      await expectLater(
        admin.change(item, BookingAction.cancel),
        throwsA(isA<HotelException>()),
      );
      await admin.change(item, BookingAction.checkOut);
      expect(catalog.available(item.room, item.stay), isTrue);
    },
  );
}
