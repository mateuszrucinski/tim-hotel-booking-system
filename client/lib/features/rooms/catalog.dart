import '../auth/account.dart';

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
  const Room(this.number, this.type, this.price, this.description);
  int total(Stay stay) => price * stay.nights;
}

enum Period {
  current('Bieżące'),
  upcoming('Nadchodzące'),
  history('Historia');

  const Period(this.label);
  final String label;
}

class Reservation {
  final String code, owner;
  final Room room;
  final Stay stay;
  bool _cancelled = false;
  Reservation(this.code, this.owner, this.room, this.stay);
  bool get cancelled => _cancelled;
  Period period(DateTime today) {
    if (cancelled || !stay.end.isAfter(today)) return Period.history;
    return stay.start.isAfter(today) ? Period.upcoming : Period.current;
  }
}

class RoomCatalog {
  final List<Room> _rooms;
  List<Room> get rooms => List.unmodifiable(_rooms);
  int get priceLimit => _rooms.fold<int>(
    600,
    (limit, r) => r.price > limit ? ((r.price + 99) ~/ 100) * 100 : limit,
  );
  bool hasNumber(int number) => _rooms.any((room) => room.number == number);

  bool saveRoom(Room room, {Room? original}) {
    if (room.number <= 0 || room.price <= 0) return false;
    if (original == null) {
      if (hasNumber(room.number)) return false;
      _rooms.add(room);
      _rooms.sort((a, b) => a.number.compareTo(b.number));
    } else {
      final index = _rooms.indexOf(original);
      if (index < 0 || original.number != room.number) return false;
      _rooms[index] = room;
    }
    return true;
  }

  bool removeRoom(Room room, DateTime today) {
    if (_reservations.any(
      (r) => r.room.number == room.number && r.period(today) != Period.history,
    )) {
      return false;
    }
    return _rooms.remove(room);
  }

  final _reservations = <Reservation>[];
  RoomCatalog(List<Room> rooms) : _rooms = List.of(rooms);
  factory RoomCatalog.demo(DateTime today) {
    DateTime day(int offset) =>
        DateTime(today.year, today.month, today.day + offset);
    final catalog = RoomCatalog(const [
      Room(101, RoomType.single, 180, 'Widok na ogród • biurko'),
      Room(102, RoomType.single, 210, 'Balkon • widok na las'),
      Room(201, RoomType.doubleRoom, 290, 'Podwójne łóżko • balkon'),
      Room(202, RoomType.doubleRoom, 320, 'Dwa łóżka • widok na góry'),
      Room(301, RoomType.suite, 480, 'Salon • taras z widokiem na góry'),
      Room(302, RoomType.suite, 550, 'Dwie sypialnie • taras'),
    ]);
    void seed(String user, int number, int start, int end) {
      catalog.reserve(
        '$user@example.com',
        catalog.rooms.firstWhere((r) => r.number == number),
        Stay(day(start), day(end)),
      );
    }

    seed('anna', 102, 0, 2);
    seed('anna', 202, 2, 5);
    seed('jan', 302, 0, 4);
    seed('anna', 301, -10, -7);
    seed('jan', 201, 6, 9);
    return catalog;
  }

  List<Reservation> forAdmin(DemoAccount account) =>
      account.role == Role.admin ? List.unmodifiable(_reservations) : const [];

  List<Reservation> forGuest(String email) =>
      _reservations.where((r) => r.owner == email).toList()
        ..sort((a, b) => a.stay.start.compareTo(b.stay.start));

  bool available(Room room, Stay stay) => !_reservations.any(
    (r) =>
        !r.cancelled && r.room.number == room.number && r.stay.overlaps(stay),
  );

  Reservation? reserve(String email, Room room, Stay stay) {
    if (!_rooms.contains(room) || !available(room, stay)) return null;
    final booking = Reservation(
      'HP-${1001 + _reservations.length}',
      email,
      room,
      stay,
    );
    _reservations.add(booking);
    return booking;
  }

  bool cancel(String email, Reservation booking, DateTime today) =>
      booking.owner == email && _cancel(booking, today);

  bool cancelAsAdmin(
    DemoAccount account,
    Reservation booking,
    DateTime today,
  ) => account.role == Role.admin && _cancel(booking, today);

  bool _cancel(Reservation booking, DateTime today) {
    if (!_reservations.contains(booking) ||
        booking.period(today) == Period.history) {
      return false;
    }
    booking._cancelled = true;
    return true;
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
            available(room, stay),
      )
      .toList();
}
