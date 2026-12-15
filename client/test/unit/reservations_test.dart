import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';

void main() {
  test('Tylko właściciel może anulować i zwolnić termin', () {
    final today = DateTime(2026, 1, 1);
    final catalog = RoomCatalog.demo(today);
    final room = catalog.rooms.first;
    final stay = Stay(today, DateTime(2026, 1, 3));
    final booking = catalog.reserve('a', room, stay)!;
    expect(catalog.forGuest('b'), isEmpty);
    expect(catalog.cancel('b', booking, today), isFalse);
    expect(catalog.reserve('b', room, stay), isNull);
    expect(catalog.cancel('a', booking, today), isTrue);
    expect(catalog.cancel('a', booking, today), isFalse);
    expect(booking.period(today), Period.history);
    expect(catalog.reserve('b', room, stay), isNotNull);
  });
  test('Przyjazd rozpoczyna pobyt, wyjazd przenosi go do historii', () {
    final today = DateTime(2026, 1, 1);
    final catalog = RoomCatalog.demo(today);
    final b = catalog.reserve(
      'a',
      catalog.rooms.first,
      Stay(DateTime(2026, 1, 2), DateTime(2026, 1, 3)),
    )!;
    expect(b.period(today), Period.upcoming);
    expect(b.period(b.stay.start), Period.current);
    expect(b.period(b.stay.end), Period.history);
    expect(catalog.cancel('a', b, b.stay.end), isFalse);
  });
}
