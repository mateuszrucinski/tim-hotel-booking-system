import '../features/auth/account.dart';
import '../features/rooms/catalog.dart';
import 'hotel_api.dart';

abstract interface class ReservationsRepository {
  Future<List<Reservation>> bookings();
  Future<Reservation> change(Reservation booking, BookingAction action);
}

Reservation reservationFromApi(JsonObject data) {
  final stay = Stay(
    DateTime.parse(data['checkIn']),
    DateTime.parse(data['checkOut']),
  );
  final total = data['totalPrice'] as num;
  // Rezerwacja zawiera historyczną kwotę i typ, nawet gdy zmienił się cennik.
  final room = Room(
    data['roomNumber'] as int,
    roomTypeFromApi(data['roomType']),
    total / stay.nights,
    '',
  );
  return Reservation(
    data['code'] as String,
    data['guest']['email'] as String? ?? '',
    room,
    stay,
    guestId: data['guest']['id'] as String?,
    guestName: data['guest']['name'] as String?,
    totalPrice: total,
    status: switch (data['status']) {
      'ACTIVE' => BookingStatus.active,
      'CHECKED_IN' => BookingStatus.checkedIn,
      'CHECKED_OUT' => BookingStatus.checkedOut,
      'CANCELLED' => BookingStatus.cancelled,
      _ => throw const FormatException('Nieznany status rezerwacji'),
    },
  );
}

class ApiReservationsRepository implements ReservationsRepository {
  ApiReservationsRepository.guest(this.api) : _listPath = 'reservations';
  ApiReservationsRepository.admin(this.api) : _listPath = 'admin/reservations';

  final HotelApi api;
  final String _listPath;

  @override
  Future<List<Reservation>> bookings() => api.request(
    _listPath,
    (data) =>
        (data as List).cast<JsonObject>().map(reservationFromApi).toList(),
  );

  @override
  Future<Reservation> change(Reservation booking, BookingAction action) {
    final path = switch (action) {
      BookingAction.cancel => 'cancel',
      BookingAction.checkIn => 'check-in',
      BookingAction.checkOut => 'check-out',
    };
    return api.request(
      'reservations/${Uri.encodeComponent(booking.code)}/$path',
      (data) => reservationFromApi(data as JsonObject),
      method: 'POST',
    );
  }
}

class DemoAdminReservationsRepository implements ReservationsRepository {
  DemoAdminReservationsRepository(this.catalog, this.account);
  final RoomCatalog catalog;
  final Account account;

  @override
  Future<List<Reservation>> bookings() async => catalog.forAdmin(account);

  @override
  Future<Reservation> change(Reservation booking, BookingAction action) async {
    final now = DateTime.now();
    if (!catalog.changeAsAdmin(
      account,
      booking,
      action,
      DateTime(now.year, now.month, now.day),
    )) {
      throw const HotelException(
        'Nie można zmienić tej rezerwacji.',
        status: 409,
      );
    }
    return booking;
  }
}
