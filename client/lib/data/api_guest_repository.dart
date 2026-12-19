import 'package:http/http.dart' as http;

import '../features/rooms/catalog.dart';
import 'guest_repository.dart';
import 'hotel_api.dart';

Reservation _booking(JsonObject data) {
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

class ApiGuestRepository implements GuestRepository {
  ApiGuestRepository(
    Uri base,
    http.Client client,
    Future<String?> Function() accessToken,
  ) : api = HotelApi(base, client, accessToken);
  final HotelApi api;

  @override
  Future<List<Room>> search(
    Stay stay, {
    RoomType? type,
    required int min,
    int? max,
  }) => api.rooms(
    query: {
      ...stayDates(stay),
      if (type != null) 'type': apiRoomTypes[type]!,
      'minPrice': '$min',
      if (max != null) 'maxPrice': '$max',
    },
  );

  @override
  Future<List<Reservation>> bookings() => api.request(
    'reservations',
    (data) => (data as List).cast<JsonObject>().map(_booking).toList(),
  );

  @override
  Future<Reservation> reserve(Room room, Stay stay) => api.request(
    'reservations',
    (data) => _booking(data as JsonObject),
    method: 'POST',
    body: {'roomNumber': room.number, ...stayDates(stay)},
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
      (data) => _booking(data as JsonObject),
      method: 'POST',
    );
  }
}
