import '../features/rooms/catalog.dart';
import 'hotel_api.dart';

typedef RoomInventory = ({List<Room> rooms, Set<int> available});

abstract interface class AdminRoomsRepository {
  bool get requiresDescription;
  Future<RoomInventory> load(Stay night);
  Future<Room> save(Room room, {Room? original});
  Future<void> remove(Room room);
}

class ApiAdminRoomsRepository implements AdminRoomsRepository {
  ApiAdminRoomsRepository(this.api);
  final HotelApi api;

  @override
  bool get requiresDescription => true;

  @override
  Future<RoomInventory> load(Stay night) async {
    // Zapytanie z datami pomija zajęte pokoje, dlatego listę wszystkich pobieramy osobno.
    final lists = await Future.wait([
      api.rooms(),
      api.rooms(query: stayDates(night)),
    ]);
    return (
      rooms: lists.first,
      available: {for (final room in lists.last) room.number},
    );
  }

  @override
  Future<Room> save(Room room, {Room? original}) {
    if (original != null && original.number != room.number) {
      throw const HotelException('Nie można zmienić numeru pokoju.');
    }
    return api.request(
      original == null ? 'admin/rooms' : 'admin/rooms/${original.number}',
      (data) => roomFromApi(data as JsonObject),
      method: original == null ? 'POST' : 'PUT',
      body: {
        if (original == null) 'number': room.number,
        'type': apiRoomTypes[room.type],
        'pricePerNight': room.price,
        'description': room.description.trim(),
      },
    );
  }

  @override
  Future<void> remove(Room room) =>
      api.request<void>('admin/rooms/${room.number}', (_) {}, method: 'DELETE');
}

class DemoAdminRoomsRepository implements AdminRoomsRepository {
  DemoAdminRoomsRepository(this.catalog);
  final RoomCatalog catalog;

  @override
  bool get requiresDescription => false;

  @override
  Future<RoomInventory> load(Stay night) async => (
    rooms: catalog.rooms,
    available: {
      for (final r in catalog.rooms)
        if (catalog.available(r, night)) r.number,
    },
  );

  @override
  Future<Room> save(Room room, {Room? original}) async {
    if (!catalog.saveRoom(room, original: original)) {
      throw const HotelException('Nie udało się zapisać pokoju.');
    }
    return room;
  }

  @override
  Future<void> remove(Room room) async {
    final now = DateTime.now();
    if (!catalog.removeRoom(room, DateTime(now.year, now.month, now.day))) {
      throw const HotelException(
        'Nie można usunąć pokoju z bieżącą lub przyszłą rezerwacją.',
      );
    }
  }
}
