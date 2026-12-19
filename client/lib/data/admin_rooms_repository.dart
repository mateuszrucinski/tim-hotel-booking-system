import '../features/rooms/catalog.dart';
import 'hotel_api.dart';

typedef RoomInventory = ({List<Room> rooms, Set<int> available});

abstract interface class AdminRoomsRepository {
  bool get requiresDescription;
  Future<RoomInventory> load(Stay night);
  Future<Set<DateTime>> occupiedNights(Room room, Stay window);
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
  Future<Set<DateTime>> occupiedNights(Room room, Stay window) {
    final from = apiDate(window.start);
    final to = apiDate(window.end);
    return api.request('rooms/${room.number}/availability', (data) {
      final response = data as JsonObject;
      if (response['roomNumber'] != room.number ||
          response['from'] != from ||
          response['to'] != to) {
        throw const FormatException('Inny pokój lub zakres dat');
      }
      return (response['occupiedNights'] as List).cast<String>().map((value) {
        final date = DateTime.parse(value);
        if (apiDate(date) != value ||
            date.isBefore(window.start) ||
            !date.isBefore(window.end)) {
          throw const FormatException('Nieprawidłowa data zajętej nocy');
        }
        return date;
      }).toSet();
    }, query: {'from': from, 'to': to});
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
  Future<Set<DateTime>> occupiedNights(Room room, Stay window) async {
    final occupied = <DateTime>{};
    var day = window.start;
    while (day.isBefore(window.end)) {
      final next = DateTime(day.year, day.month, day.day + 1);
      if (!catalog.available(room, Stay(day, next))) occupied.add(day);
      day = next;
    }
    return occupied;
  }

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
