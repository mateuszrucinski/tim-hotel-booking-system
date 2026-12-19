import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../features/rooms/catalog.dart';
import 'guest_repository.dart';

typedef _Json = Map<String, dynamic>;

const _types = {
  RoomType.single: 'SINGLE',
  RoomType.doubleRoom: 'DOUBLE',
  RoomType.suite: 'SUITE',
};

RoomType _type(Object? value) =>
    _types.keys.firstWhere((type) => _types[type] == value);

Map<String, String> _dates(Stay stay) => {
  'checkIn': stay.start.toIso8601String().split('T').first,
  'checkOut': stay.end.toIso8601String().split('T').first,
};

Room _room(_Json data) => Room(
  data['number'] as int,
  _type(data['type']),
  data['pricePerNight'] as num,
  data['description'] as String,
);

Reservation _booking(_Json data) {
  final stay = Stay(
    DateTime.parse(data['checkIn']),
    DateTime.parse(data['checkOut']),
  );
  final total = data['totalPrice'] as num;
  // Rezerwacja zawiera historyczną kwotę i typ, nawet gdy zmienił się cennik.
  final room = Room(
    data['roomNumber'] as int,
    _type(data['roomType']),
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
  ApiGuestRepository(this.base, this.client, this.accessToken);
  final Uri base;
  final http.Client client;
  final Future<String?> Function() accessToken;

  @override
  Future<List<Room>> search(
    Stay stay, {
    RoomType? type,
    required int min,
    int? max,
  }) => _request(
    'rooms',
    (data) => (data as List).cast<_Json>().map(_room).toList(),
    query: {
      ..._dates(stay),
      if (type != null) 'type': _types[type]!,
      'minPrice': '$min',
      if (max != null) 'maxPrice': '$max',
    },
  );

  @override
  Future<List<Reservation>> bookings() => _request(
    'reservations',
    (data) => (data as List).cast<_Json>().map(_booking).toList(),
  );

  @override
  Future<Reservation> reserve(Room room, Stay stay) => _request(
    'reservations',
    (data) => _booking(data as _Json),
    post: true,
    body: {'roomNumber': room.number, ..._dates(stay)},
  );

  @override
  Future<Reservation> change(Reservation booking, BookingAction action) {
    final path = switch (action) {
      BookingAction.cancel => 'cancel',
      BookingAction.checkIn => 'check-in',
      BookingAction.checkOut => 'check-out',
    };
    return _request(
      'reservations/${Uri.encodeComponent(booking.code)}/$path',
      (data) => _booking(data as _Json),
      post: true,
    );
  }

  static const _expired = GuestException(
    'Sesja wygasła. Wyloguj się i zaloguj ponownie.',
    status: 401,
  );

  Future<T> _request<T>(
    String path,
    T Function(Object?) parse, {
    Map<String, String>? query,
    bool post = false,
    _Json? body,
  }) async {
    const timeout = Duration(seconds: 15);
    final url = base.resolve(path).replace(queryParameters: query);
    final http.Response response;
    try {
      final token = await accessToken().timeout(timeout);
      if (token == null || token.isEmpty) throw _expired;
      final headers = {
        'Authorization': 'Bearer $token',
        if (body != null) 'Content-Type': 'application/json',
      };
      response =
          await (post
                  ? client.post(
                      url,
                      headers: headers,
                      body: body == null ? null : jsonEncode(body),
                    )
                  : client.get(url, headers: headers))
              .timeout(timeout);
    } on GuestException {
      rethrow;
    } catch (_) {
      throw GuestException(
        post
            ? 'Nie udało się potwierdzić operacji. Sprawdź listę rezerwacji.'
            : 'Nie udało się połączyć z serwerem.',
      );
    }
    final status = response.statusCode;
    if (status == 401) throw _expired;
    if (status == 403) {
      throw const GuestException(
        'Brak uprawnień do tej operacji.',
        status: 403,
      );
    }
    if (status < 200 || status >= 300) {
      String? detail;
      if (status < 500) {
        try {
          final problem = jsonDecode(utf8.decode(response.bodyBytes));
          if (problem is _Json && problem['detail'] is String) {
            detail = problem['detail'];
          }
        } on FormatException {
          // Pośrednik HTTP może zwrócić stronę błędu zamiast JSON.
        }
      }
      throw GuestException(
        detail ?? 'Serwer nie mógł wykonać operacji. Spróbuj ponownie.',
        status: status,
      );
    }
    try {
      return parse(jsonDecode(utf8.decode(response.bodyBytes)));
    } catch (_) {
      throw const GuestException('Serwer zwrócił nieprawidłowe dane.');
    }
  }
}
