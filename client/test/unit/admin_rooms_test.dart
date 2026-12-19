import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/admin/room_form.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';

void main() {
  final today = DateTime(2026, 1, 1);
  test('Numer wymaga dodatniej liczby całkowitej do 9999', () {
    for (final input in [null, '', '0', '-1', '10000', '2.5', '0x10', 'abc']) {
      expect(validateRoomValue(input), isNotNull, reason: 'Wartość: $input');
    }
    expect(validateRoomValue(' 250 '), isNull);
  });

  test('Cena i opis zgodne z API pokoi', () {
    for (final invalid in [
      '0',
      '0,99',
      '100000.01',
      '12,333',
      '1e3',
      'NaN',
      '-10',
      '',
    ]) {
      expect(parseRoomPrice(invalid), isNull, reason: invalid);
    }
    expect(parseRoomPrice('1'), 1);
    expect(parseRoomPrice(' 280,75 '), 280.75);
    expect(parseRoomPrice('100000.00'), 100000);
    expect(validateDescription('  ', requiredDescription: true), isNotNull);
    expect(validateDescription('', requiredDescription: false), isNull);
    expect(
      validateDescription('a' * 201, requiredDescription: true),
      isNotNull,
    );
    expect(validateDescription('a' * 200, requiredDescription: true), isNull);
  });
  test('Zajęty numer jest niedozwolony tylko przy dodawaniu', () {
    final catalog = RoomCatalog.demo(today);
    expect(validateRoomValue('0101', isTaken: catalog.hasNumber), isNotNull);
    expect(validateRoomValue('103', isTaken: catalog.hasNumber), isNull);
    expect(validateRoomValue('101'), isNull);
  });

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
  test('Edycja nie może zmienić numeru pokoju', () {
    const original = Room(101, RoomType.single, 180, 'Balkon');
    final catalog = RoomCatalog([original]);
    const changed = Room(105, RoomType.doubleRoom, 300, 'Taras');
    expect(catalog.saveRoom(changed, original: original), isFalse);
    expect(catalog.rooms.single, same(original));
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
