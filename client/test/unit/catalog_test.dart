import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';

void main() {
  DateTime day(int n) => DateTime(2026, 3, 28 + n);
  final catalog = RoomCatalog.demo(day(0));
  test('Pobyt rozliczany według dat i cena na granicy filtra', () {
    final stay = Stay(day(0), day(2));
    final rooms = catalog.search(
      stay,
      min: 320,
      max: 320,
      type: RoomType.doubleRoom,
    );
    expect(rooms.single.total(stay), 640);
    expect(() => Stay(day(0), day(0)), throwsArgumentError);
  });
  test('Kolizja i wymiana gości tego samego dnia', () {
    List<Room> find(int d) =>
        catalog.search(Stay(day(d), day(d + 1)), min: 200, max: 220);
    expect(find(1), isEmpty);
    expect(find(2).single.number, 102);
  });
}
