import '../features/rooms/catalog.dart';

abstract interface class GuestRepository {
  Future<List<Room>> search(
    Stay stay, {
    RoomType? type,
    required int min,
    int? max,
  });
  Future<List<Reservation>> bookings();
  Future<Reservation> reserve(Room room, Stay stay);
  Future<Reservation> change(Reservation booking, BookingAction action);
}

class GuestException implements Exception {
  const GuestException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => message;
}

class DemoGuestRepository implements GuestRepository {
  DemoGuestRepository(this.catalog, this.email);
  final RoomCatalog catalog;
  final String email;

  @override
  Future<List<Room>> search(
    Stay stay, {
    RoomType? type,
    required int min,
    int? max,
  }) async => catalog.search(stay, type: type, min: min, max: max);

  @override
  Future<List<Reservation>> bookings() async => catalog.forGuest(email);

  @override
  Future<Reservation> reserve(Room room, Stay stay) async =>
      catalog.reserve(email, room, stay) ??
      (throw const GuestException('Termin jest już zajęty.', status: 409));

  @override
  Future<Reservation> change(Reservation booking, BookingAction action) async {
    final now = DateTime.now();
    if (!catalog.change(
      email,
      booking,
      action,
      DateTime(now.year, now.month, now.day),
    )) {
      throw const GuestException(
        'Nie można zmienić tej rezerwacji.',
        status: 409,
      );
    }
    return booking;
  }
}
