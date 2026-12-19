import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/admin_rooms_repository.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const room = Room(42, RoomType.doubleRoom, 345.67, 'Łóżko i stół');
  const data = {
    'number': 42,
    'type': 'DOUBLE',
    'pricePerNight': 345.67,
    'description': 'Łóżko i stół',
  };
  final requests = <http.Request>[];
  late ApiAdminRoomsRepository repository;
  late http.Response response;
  final night = Stay(DateTime(2027, 3, 31), DateTime(2027, 4, 1));

  http.Response json(Object value, int status) =>
      http.Response.bytes(utf8.encode(jsonEncode(value)), status);

  setUp(() {
    requests.clear();
    final client = MockClient((req) async {
      requests.add(req);
      if (req.method == 'GET' && req.url.hasQuery) return json([data], 200);
      return response;
    });
    repository = ApiAdminRoomsRepository(
      HotelApi(
        Uri.parse('https://hotel.example.com/api/'),
        client,
        () async => 'token',
      ),
    );
  });

  test(
    'Lista zawiera również pokoje zajęte, daty dotyczą tylko dostępności',
    () async {
      response = json([
        data,
        {...data, 'number': 43},
      ], 200);
      final list = await repository.load(night);
      expect(list.rooms.map((r) => r.number), [42, 43]);
      expect(list.available, {42});
      expect(requests.map((r) => r.url.path), ['/api/rooms', '/api/rooms']);
      expect(requests.singleWhere((r) => r.url.hasQuery).url.queryParameters, {
        'checkIn': '2027-03-31',
        'checkOut': '2027-04-01',
      });
      expect(requests.where((r) => !r.url.hasQuery), hasLength(1));
    },
  );

  test('Dodawanie, edycja i usuwanie z odpowiedzią 204', () async {
    response = json(data, 201);
    final created = await repository.save(room);
    expect(created.type, room.type);
    expect(created.description, room.description);
    expect(jsonDecode(utf8.decode(requests.single.bodyBytes)), data);
    const changed = Room(42, RoomType.single, 120.50, '  Taras  ');
    final update = {
      'type': 'SINGLE',
      'pricePerNight': 120.50,
      'description': 'Taras',
    };
    response = json({...update, 'number': 42}, 200);
    final edited = await repository.save(changed, original: created);
    expect(edited.price, 120.5);
    expect(jsonDecode(requests.last.body), update);
    response = http.Response('', 204);
    await repository.remove(edited);
    expect(requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/admin/rooms',
      'PUT /api/admin/rooms/42',
      'DELETE /api/admin/rooms/42',
    ]);
    expect(requests.last.body, isEmpty);
    for (final req in requests) {
      expect(req.headers['Authorization'], 'Bearer token');
    }
  });

  test('Numer przy edycji musi pozostać bez zmian', () async {
    await expectLater(
      () => repository.save(
        const Room(41, RoomType.single, 100, 'Las'),
        original: room,
      ),
      throwsA(isA<HotelException>()),
    );
    expect(requests, isEmpty);
  });

  test('Konflikt numeru, walidacja, brak dostępu i odmowa usunięcia', () async {
    response = json({'detail': 'Numer zajęty.'}, 409);
    await expectLater(
      repository.save(room),
      throwsA(
        isA<HotelException>().having((e) => e.message, 'opis', 'Numer zajęty.'),
      ),
    );
    response = json({
      'detail': 'Popraw zaznaczone pola.',
      'errors': {'description': 'Podaj opis pokoju.'},
    }, 400);
    await expectLater(
      repository.save(room),
      throwsA(
        isA<HotelException>().having(
          (e) => e.message,
          'opis',
          'Podaj opis pokoju.',
        ),
      ),
    );
    response = json({'detail': 'Pokój ma rezerwacje.'}, 409);
    await expectLater(
      repository.remove(room),
      throwsA(
        isA<HotelException>().having(
          (e) => e.message,
          'opis',
          'Pokój ma rezerwacje.',
        ),
      ),
    );
    response = http.Response('', 403);
    await expectLater(
      repository.remove(room),
      throwsA(isA<HotelException>().having((e) => e.status, 'status', 403)),
    );
  });
}
