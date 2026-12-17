import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/admin/reservation_filters.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';

void main() {
  final today = DateTime(2026, 5, 10);
  late RoomCatalog catalog;
  late List<Reservation> bookings;

  setUp(() {
    catalog = RoomCatalog.demo(today);
    bookings = catalog.forAdmin(DemoAccount.admin);
  });

  test('Tylko administrator ma dostęp do rezerwacji wszystkich gości', () {
    expect(catalog.forAdmin(DemoAccount.anna), isEmpty);
    expect(bookings, hasLength(5));
    expect(bookings.map((b) => b.owner).toSet(), {
      DemoAccount.anna.email,
      DemoAccount.jan.email,
    });
    final booking = bookings.firstWhere(
      (b) => b.owner == DemoAccount.jan.email,
    );
    expect(catalog.cancelAsAdmin(DemoAccount.anna, booking, today), isFalse);
    expect(booking.cancelled, isFalse);
    expect(catalog.forGuest(DemoAccount.anna.email), isNot(contains(booking)));
  });

  test('Kolejność pobytów i wyszukiwanie po kodzie lub numerze pokoju', () {
    final results = filterReservations(bookings, today: today);
    expect(results.map((b) => b.room.number), [102, 302, 202, 201, 301]);
    expect(filterReservations(bookings, today: today, query: ' hp-1003 '), [
      results[1],
    ]);
    expect(filterReservations(bookings, today: today, query: '302'), [
      results[1],
    ]);
  });

  test(
    'Filtry łączą gościa, status i nakładające się noce bez dnia wyjazdu',
    () {
      final dates = Stay(DateTime(2026, 5, 12), DateTime(2026, 5, 13));
      final results = filterReservations(bookings, today: today, dates: dates);
      expect(results.map((b) => b.room.number), [302, 202]);
      final filtered = filterReservations(
        bookings,
        today: today,
        dates: dates,
        query: ' ANNA@',
        status: ReservationStatus.upcoming,
      );
      expect(filtered.single.room.number, 202);
      expect(
        filterReservations(
          bookings,
          today: today,
          dates: dates,
          query: 'anna',
          status: ReservationStatus.current,
        ),
        isEmpty,
      );
    },
  );

  test('Anulowanie zwalnia pokój i zachowuje rezerwację w historii gościa', () {
    final booking = bookings.firstWhere(
      (b) => b.period(today) == Period.upcoming,
    );
    expect(catalog.available(booking.room, booking.stay), isFalse);
    expect(catalog.cancelAsAdmin(DemoAccount.admin, booking, today), isTrue);
    expect(catalog.available(booking.room, booking.stay), isTrue);
    expect(catalog.forGuest(booking.owner), contains(booking));
    expect(booking.period(today), Period.history);
    expect(catalog.cancelAsAdmin(DemoAccount.admin, booking, today), isFalse);
    expect(
      filterReservations(
        bookings,
        today: today,
        status: ReservationStatus.cancelled,
      ),
      [booking],
    );
    final ended = filterReservations(
      bookings,
      today: today,
      status: ReservationStatus.completed,
    ).single;
    expect(catalog.cancelAsAdmin(DemoAccount.admin, ended, today), isFalse);
    final unknown = RoomCatalog.demo(today).forAdmin(DemoAccount.admin).first;
    expect(catalog.cancelAsAdmin(DemoAccount.admin, unknown, today), isFalse);
  });
}
