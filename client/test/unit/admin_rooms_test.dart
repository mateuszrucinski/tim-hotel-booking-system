import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';

void main() {
  final today = DateTime(2026, 1, 1);
  test('Dodawanie, walidacja i usuwanie pokoju', () {
    final catalog = RoomCatalog.demo(today);
    const room = Room(400, RoomType.suite, 820, 'Taras');
    expect(catalog.saveRoom(room), isTrue);
    expect(catalog.saveRoom(room), isFalse);
    expect(catalog.saveRoom(const Room(401, RoomType.single, 0, '')), isFalse);
    expect(
      catalog.search(
        Stay(today, DateTime(2026, 1, 2)),
        min: 0,
        max: catalog.priceLimit,
      ),
      contains(room),
    );
    expect(catalog.removeRoom(room, today), isTrue);
    expect(catalog.rooms, isNot(contains(room)));
  });
  test('Zmiana ceny zachowuje rezerwację i jej kwotę', () {
    final catalog = RoomCatalog.demo(today);
    final bookings = catalog.forGuest('anna@example.com');
    for (final booking in bookings) {
      expect(
        catalog.removeRoom(booking.room, today),
        booking.period(today) == Period.history,
      );
    }
    final current = bookings.firstWhere(
      (b) => b.period(today) == Period.current,
    );
    const edited = Room(102, RoomType.single, 350, 'Las');
    expect(catalog.saveRoom(edited, original: current.room), isTrue);
    expect(current.room.price, 210);
    expect(catalog.available(edited, current.stay), isFalse);
    expect(catalog.removeRoom(edited, today), isFalse);
  });
}
