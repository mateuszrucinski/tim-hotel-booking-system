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
  final int number;
  final num price;
  final RoomType type;
  final String description;
  const Room(this.number, this.type, this.price, this.description);
  num total(Stay stay) => price is int
      ? price * stay.nights
      : (price * 100).round() * stay.nights / 100;
}

String pln(num amount) {
  final value = amount == amount.round()
      ? amount.toStringAsFixed(0)
      : amount.toStringAsFixed(2).replaceAll('.', ',');
  return '$value zł';
}

enum Period {
  current('Bieżące'),
  upcoming('Nadchodzące'),
  history('Historia');

  const Period(this.label);
  final String label;
}

enum BookingStatus { active, checkedIn, checkedOut, cancelled }

enum BookingAction { cancel, checkIn, checkOut }

class Reservation {
  final String code, owner;
  final String? guestName, guestId;
  final Room room;
  final Stay stay;
  final num totalPrice;
  BookingStatus _status;
  Reservation(
    this.code,
    this.owner,
    this.room,
    this.stay, {
    this.guestName,
    this.guestId,
    this._status = BookingStatus.active,
    num? totalPrice,
  }) : totalPrice = totalPrice ?? room.total(stay);
  BookingStatus get status => _status;
  bool get cancelled => status == BookingStatus.cancelled;
  bool get blocksRoom =>
      status == BookingStatus.active || status == BookingStatus.checkedIn;

  bool allows(BookingAction action, DateTime today) => switch (action) {
    BookingAction.cancel =>
      status == BookingStatus.active && stay.end.isAfter(today),
    BookingAction.checkIn =>
      status == BookingStatus.active && period(today) == Period.current,
    BookingAction.checkOut => status == BookingStatus.checkedIn,
  };

  Period period(DateTime today) {
    if (status == BookingStatus.checkedIn) return Period.current;
    if (!blocksRoom || !stay.end.isAfter(today)) return Period.history;
    return stay.start.isAfter(today) ? Period.upcoming : Period.current;
  }
}

class RoomCatalog {
  final List<Room> _rooms;
  List<Room> get rooms => List.unmodifiable(_rooms);
  int get priceLimit => _rooms.fold<int>(
    600,
    (limit, r) => r.price > limit ? (r.price / 100).ceil() * 100 : limit,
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

  List<Reservation> forAdmin(Account account) =>
      account.role == Role.admin ? List.unmodifiable(_reservations) : const [];

  List<Reservation> forGuest(String email) =>
      _reservations.where((r) => r.owner == email).toList()
        ..sort((a, b) => a.stay.start.compareTo(b.stay.start));

  bool available(Room room, Stay stay) => !_reservations.any(
    (r) =>
        r.blocksRoom && r.room.number == room.number && r.stay.overlaps(stay),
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
      change(email, booking, BookingAction.cancel, today);

  bool change(
    String email,
    Reservation booking,
    BookingAction action,
    DateTime today,
  ) {
    if (booking.owner != email ||
        !_reservations.contains(booking) ||
        !booking.allows(action, today)) {
      return false;
    }
    booking._status = switch (action) {
      BookingAction.cancel => BookingStatus.cancelled,
      BookingAction.checkIn => BookingStatus.checkedIn,
      BookingAction.checkOut => BookingStatus.checkedOut,
    };
    return true;
  }

  bool changeAsAdmin(
    Account account,
    Reservation booking,
    BookingAction action,
    DateTime today,
  ) =>
      account.role == Role.admin &&
      change(booking.owner, booking, action, today);

  bool cancelAsAdmin(Account account, Reservation booking, DateTime today) =>
      changeAsAdmin(account, booking, BookingAction.cancel, today);

  List<Room> search(Stay stay, {RoomType? type, required int min, int? max}) =>
      rooms
          .where(
            (room) =>
                (type == null || room.type == type) &&
                room.price >= min &&
                (max == null || room.price <= max) &&
                available(room, stay),
          )
          .toList();
}
