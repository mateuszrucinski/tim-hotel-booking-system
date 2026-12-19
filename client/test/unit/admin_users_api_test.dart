import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/admin_users_repository.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const guest = {
    'id': 'guest-4',
    'name': 'Łucja Kot',
    'email': 'L.Kot@example.com',
    'role': 'GUEST',
    'enabled': false,
  };

  ApiAdminUsersRepository repository(Object data, {int status = 200}) =>
      ApiAdminUsersRepository(
        HotelApi(
          Uri.parse('https://hotel.example.com/api/'),
          MockClient((req) async {
            expect(req.method, 'GET');
            expect(req.url.path, '/api/admin/users');
            expect(req.headers['Authorization'], 'Bearer admin-token');
            return http.Response.bytes(utf8.encode(jsonEncode(data)), status);
          }),
          () async => 'admin-token',
        ),
      );

  test('Odczyt i filtrowanie kont hotelowych z API', () async {
    final users = await repository([
      guest,
      {
        ...guest,
        'id': 'admin',
        'role': 'ADMIN',
        'enabled': true,
        'name': 'Jan',
      },
    ]).users();
    expect(users.first.id, 'guest-4');
    expect(users.first.enabled, isFalse);
    expect(filterUsers(users, query: ' łUCja ').single.name, 'Łucja Kot');
    expect(
      filterUsers(users, query: 'l.kot', role: Role.guest).single.id,
      'guest-4',
    );
    expect(filterUsers(users, role: Role.admin).single.name, 'Jan');
  });

  test('Odmowa dostępu i awaria katalogu nie zwracają kont demo', () async {
    for (final status in [403, 503]) {
      await expectLater(
        repository([], status: status).users(),
        throwsA(
          isA<HotelException>().having((e) => e.status, 'status', status),
        ),
      );
    }
  });

  test('Konto bez ID lub z nieznaną rolą wymaga poprawienia danych', () async {
    for (final data in [
      {...guest, 'id': ''},
      {...guest, 'role': 'OTHER'},
    ]) {
      await expectLater(
        repository([data]).users(),
        throwsA(isA<HotelException>()),
      );
    }
  });
}
