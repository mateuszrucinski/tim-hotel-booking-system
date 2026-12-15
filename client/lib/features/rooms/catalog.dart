enum RoomType {
  single('Jednoosobowy'),
  doubleRoom('Dwuosobowy'),
  suite('Apartament');

  const RoomType(this.label);
  final String label;
}

class Stay {
  final DateTime start, end;
  Stay(this.start, this.end) {
    if (nights <= 0) throw ArgumentError('Wyjazd musi być po przyjeździe');
  }
  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  int get nights => _day(end).difference(_day(start)).inDays;
  bool overlaps(Stay other) =>
      start.isBefore(other.end) && end.isAfter(other.start);
}

class Room {
  final int number, price;
  final RoomType type;
  final String description;
  final List<Stay> booked;
  const Room(
    this.number,
    this.type,
    this.price,
    this.description, [
    this.booked = const [],
  ]);
  int total(Stay stay) => price * stay.nights;
}

class RoomCatalog {
  final List<Room> rooms;
  RoomCatalog(this.rooms);
  factory RoomCatalog.demo(DateTime today) {
    DateTime day(int offset) =>
        DateTime(today.year, today.month, today.day + offset);
    return RoomCatalog([
      const Room(101, RoomType.single, 180, 'Widok na ogród • biurko'),
      Room(102, RoomType.single, 210, 'Balkon • widok na las', [
        Stay(day(0), day(2)),
      ]),
      const Room(201, RoomType.doubleRoom, 290, 'Podwójne łóżko • balkon'),
      Room(202, RoomType.doubleRoom, 320, 'Dwa łóżka • widok na góry', [
        Stay(day(2), day(5)),
      ]),
      const Room(301, RoomType.suite, 480, 'Salon • taras z widokiem na góry'),
      Room(302, RoomType.suite, 550, 'Dwie sypialnie • taras', [
        Stay(day(0), day(4)),
      ]),
    ]);
  }
  List<Room> search(
    Stay stay, {
    RoomType? type,
    required int min,
    required int max,
  }) => rooms
      .where(
        (room) =>
            (type == null || room.type == type) &&
            room.price >= min &&
            room.price <= max &&
            !room.booked.any(stay.overlaps),
      )
      .toList();
}
