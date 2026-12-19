import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../features/rooms/catalog.dart';

typedef JsonObject = Map<String, dynamic>;

const apiRoomTypes = {
  RoomType.single: 'SINGLE',
  RoomType.doubleRoom: 'DOUBLE',
  RoomType.suite: 'SUITE',
};

RoomType roomTypeFromApi(Object? value) =>
    apiRoomTypes.keys.firstWhere((type) => apiRoomTypes[type] == value);

String apiDate(DateTime date) => date.toIso8601String().split('T').first;

Map<String, String> stayDates(Stay stay) => {
  'checkIn': apiDate(stay.start),
  'checkOut': apiDate(stay.end),
};

Room roomFromApi(JsonObject data) => Room(
  data['number'] as int,
  roomTypeFromApi(data['type']),
  data['pricePerNight'] as num,
  data['description'] as String,
);

class HotelException implements Exception {
  const HotelException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => message;
}

class HotelApi {
  HotelApi(this.base, this.client, this.accessToken);
  final Uri base;
  final http.Client client;
  final Future<String?> Function() accessToken;

  Future<List<Room>> rooms({Map<String, String>? query}) => request(
    'rooms',
    (data) => (data as List).cast<JsonObject>().map(roomFromApi).toList(),
    query: query,
  );

  static const _expired = HotelException(
    'Sesja wygasła. Wyloguj się i zaloguj ponownie.',
    status: 401,
  );

  Future<T> request<T>(
    String path,
    T Function(Object?) parse, {
    Map<String, String>? query,
    String method = 'GET',
    JsonObject? body,
  }) async {
    const timeout = Duration(seconds: 15);
    final url = base.resolve(path).replace(queryParameters: query);
    final http.Response response;
    try {
      final token = await accessToken().timeout(timeout);
      if (token == null || token.isEmpty) throw _expired;
      final request = http.Request(method, url);
      request.headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.bodyBytes = utf8.encode(jsonEncode(body));
      }
      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on HotelException {
      rethrow;
    } catch (_) {
      throw HotelException(
        method != 'GET'
            ? 'Nie udało się potwierdzić operacji. Odśwież listę i sprawdź wynik.'
            : 'Nie udało się połączyć z serwerem.',
      );
    }
    final status = response.statusCode;
    if (status == 401) throw _expired;
    if (status == 403) {
      throw const HotelException(
        'Brak uprawnień do tej operacji.',
        status: 403,
      );
    }
    if (status < 200 || status >= 300) {
      String? detail;
      if (status < 500) {
        try {
          final problem = jsonDecode(utf8.decode(response.bodyBytes));
          if (problem is JsonObject && problem['detail'] is String) {
            detail = problem['detail'];
            final errors = problem['errors'];
            if (errors is Map && errors.isNotEmpty) {
              detail = errors.values.join(' ');
            }
          }
        } on FormatException {
          // Pośrednik HTTP może zwrócić stronę błędu zamiast JSON.
        }
      }
      throw HotelException(
        detail ?? 'Serwer nie mógł wykonać operacji. Spróbuj ponownie.',
        status: status,
      );
    }
    try {
      return parse(
        status == 204 ? null : jsonDecode(utf8.decode(response.bodyBytes)),
      );
    } catch (_) {
      throw const HotelException('Serwer zwrócił nieprawidłowe dane.');
    }
  }
}
