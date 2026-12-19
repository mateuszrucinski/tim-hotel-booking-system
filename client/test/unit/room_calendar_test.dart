import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/admin_rooms_repository.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const room = Room(42, RoomType.doubleRoom, 100, 'Balkon');
  final february = Stay(DateTime(2028, 2), DateTime(2028, 3));
  const data = {
    'roomNumber': 42,
    'from': '2028-02-01',
    'to': '2028-03-01',
    'occupiedNights': ['2028-02-01', '2028-02-29'],
  };
  late http.Request request;

  AdminRoomsRepository repository(JsonObject response) {
    final client = MockClient((req) async {
      request = req;
      return http.Response(jsonEncode(response), 200);
    });
    return ApiAdminRoomsRepository(
      HotelApi(
        Uri.parse('https://hotel.example.com/api/'),
        client,
        () async => 'token',
      ),
    );
  }

  test(
    'API – zakres do początku następnego miesiąca, również w roku przestępnym',
    () async {
      final nights = await repository(data).occupiedNights(room, february);
      expect(request.method, 'GET');
      expect(request.url.path, '/api/rooms/42/availability');
      expect(request.url.queryParameters, {
        'from': '2028-02-01',
        'to': '2028-03-01',
      });
      expect(request.headers['Authorization'], 'Bearer token');
      expect(nights, {DateTime(2028, 2, 1), DateTime(2028, 2, 29)});
      expect(
        await repository({...data, 'occupiedNights': []})
            .occupiedNights(room, february),
        isEmpty,
      );
    },
  );

  test(
    'Kalendarz odrzuca odpowiedź dla innego pokoju i nieprawidłowe daty',
    () async {
      for (final fields in [
        {'roomNumber': 43},
        {'from': '2028-01-01'},
        {
          'occupiedNights': ['2028-03-01'],
        },
        {
          'occupiedNights': ['2028-02-30'],
        },
        {'occupiedNights': null},
      ]) {
        await expectLater(
          repository({...data, ...fields}).occupiedNights(room, february),
          throwsA(isA<HotelException>()),
        );
      }
    },
  );

  test('Demo – pobyty na granicach miesiąca, wyjazd oraz anulowanie', () async {
    final catalog = RoomCatalog([room]);
    final repo = DemoAdminRoomsRepository(catalog);
    catalog.reserve(
      'a',
      room,
      Stay(DateTime(2028, 1, 30), DateTime(2028, 2, 2)),
    );
    final stay = catalog.reserve(
      'b',
      room,
      Stay(DateTime(2028, 2, 29), DateTime(2028, 3, 4)),
    )!;
    expect(await repo.occupiedNights(room, february), {
      DateTime(2028, 2),
      DateTime(2028, 2, 29),
    });
    catalog.cancel('b', stay, DateTime(2028, 2));
    expect(await repo.occupiedNights(room, february), {DateTime(2028, 2)});
  });
}
