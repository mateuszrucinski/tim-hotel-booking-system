import 'package:http/http.dart' as http;

import '../features/rooms/catalog.dart';
import 'guest_repository.dart';
import 'hotel_api.dart';
import 'reservations_repository.dart';

class ApiGuestRepository extends ApiReservationsRepository
    implements GuestRepository {
  ApiGuestRepository(
    Uri base,
    http.Client client,
    Future<String?> Function() accessToken,
  ) : super.guest(HotelApi(base, client, accessToken));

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
  Future<Reservation> reserve(Room room, Stay stay) => api.request(
    'reservations',
    (data) => reservationFromApi(data as JsonObject),
    method: 'POST',
    body: {'roomNumber': room.number, ...stayDates(stay)},
  );
}
