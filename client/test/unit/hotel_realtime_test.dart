import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/realtime/hotel_event.dart';
import 'package:hotel_booking_frontend/data/realtime/hotel_realtime.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:web_socket/testing.dart';
import 'package:web_socket/web_socket.dart';

final base = Uri.parse('https://hotel.example.com:8443/hotel/api/');
final now = DateTime.utc(2027, 1, 1);

String authenticated(int seconds) => jsonEncode({
  'type': 'authenticated',
  'expiresAt': now.add(Duration(seconds: seconds)).toIso8601String(),
});

void main() {
  test('Dostępność dotyczy tylko wspólnych nocy i właściwego pokoju', () {
    final event = HotelEvent.parse(
      '{"type":"availabilityChanged","roomNumber":101,'
      '"from":"2027-03-27","to":"2027-03-30"}',
    )!;
    Stay nights(int a, int b) =>
        Stay(DateTime(2027, 3, a), DateTime(2027, 3, b));
    expect(event.affectsRooms(nights(26, 27)), isFalse);
    expect(event.affectsRooms(nights(30, 31)), isFalse);
    expect(event.affectsRooms(nights(29, 31)), isTrue);
    expect(event.affectsRooms(nights(27, 28), roomNumber: 101), isTrue);
    expect(event.affectsRooms(nights(27, 28), roomNumber: 102), isFalse);
    expect(event.affectsReservations, isFalse);
    final room = HotelEvent.parse(
      '{"type":"roomChanged","roomNumber":101,"change":"UPDATED"}',
    )!;
    expect(room.affectsRooms(nights(1, 2)), isTrue);
    expect(room.affectsRooms(nights(1, 2), roomNumber: 102), isFalse);
    final booking = HotelEvent.parse(
      '{"type":"reservationChanged","code":"HP-1"}',
    )!;
    expect(booking.affectsReservations, isTrue);
    expect(booking.affectsRooms(nights(1, 2)), isFalse);
  });

  test('Nieznane, niepełne i błędne zdarzenia są pomijane', () {
    for (final text in [
      'to nie JSON',
      'null',
      '{"type":"inne"}',
      '{"type":"authenticated","expiresAt":"x"}',
      '{"type":"reservationChanged","code":1}',
      '{"type":"roomChanged","roomNumber":0,"change":"CREATED"}',
      for (final end in ['2027-02-30', '2027-02-03', '2027-02-02', 'x'])
        '{"type":"availabilityChanged","roomNumber":101,'
            '"from":"2027-02-03","to":"$end"}',
    ]) {
      expect(HotelEvent.parse(text), isNull, reason: text);
    }
  });

  test(
    'Jedno połączenie, token w wiadomości, odnowienie bez pełnego odświeżenia',
    () {
      fakeAsync((time) {
        final (client, server) = fakes();
        final frames = <WebSocketEvent>[];
        server.events.listen(frames.add);
        final urls = <Uri>[];
        var id = 0;
        final live = HotelRealtime(
          base,
          ({required forceRefresh}) async => 'token-${++id}',
          connect: (uri) async {
            urls.add(uri);
            return client;
          },
          now: () => now.add(time.elapsed),
        );
        final events = <HotelEvent>[];
        live.events.listen(events.add);
        live.events.listen((_) {});
        time.flushMicrotasks();
        expect(
          urls.single.toString(),
          'wss://hotel.example.com:8443/hotel/api/ws',
        );
        expect(
          frames.single,
          TextDataReceived('{"type":"authenticate","token":"token-1"}'),
        );
        const change = '{"type":"reservationChanged","code":"HP-2"}';
        server.sendText(change);
        server.sendText(authenticated(60));
        server.sendText('bad');
        server.sendText(change);
        time.elapse(const Duration(seconds: 40));
        expect(events.first, isA<LiveConnected>());
        expect((events.last as ReservationChanged).code, 'HP-2');
        expect(
          frames.last,
          TextDataReceived('{"type":"authenticate","token":"token-2"}'),
        );
        server.sendText(authenticated(340));
        time.flushMicrotasks();
        expect(events, hasLength(2));
        expect(urls, hasLength(1));
        live.close();
        time.elapse(const Duration(minutes: 10));
        expect(frames.last, CloseReceived(1000));
        expect(id, 2);
      });
    },
  );

  test('Błąd połączenia, rosnący odstęp, synchronizacja i zatrzymanie po wylogowaniu', () {
    fakeAsync((time) {
      final (client, server) = fakes();
      final attempts = <int>[];
      final live = HotelRealtime(
        Uri.parse('http://localhost:3000/api/'),
        ({required forceRefresh}) async => 'token',
        connect: (uri) async {
          attempts.add(time.elapsed.inSeconds);
          if (attempts.length != 3) throw WebSocketException();
          return client;
        },
        now: () => now,
      );
      final events = <HotelEvent>[];
      live.events.listen(events.add);
      time.elapse(const Duration(seconds: 3));
      expect(attempts, [0, 1, 3]);
      server.sendText(authenticated(300));
      time.flushMicrotasks();
      expect(events.last.affectsReservations, isTrue);
      expect(
        events.last.affectsRooms(Stay(now, now.add(const Duration(days: 1)))),
        isTrue,
      );
      server.close(1000);
      time.elapse(const Duration(seconds: 1));
      expect(attempts, [0, 1, 3, 4]);
      expect((events.last as LiveDisconnected).retrying, isTrue);
      live.close();
      time.elapse(const Duration(minutes: 1));
      expect(attempts, hasLength(4));
    });
  });

  test('4401 wymusza odnowienie tokena, 4403 kończy próby', () {
    fakeAsync((time) {
      final forced = <bool>[];
      final servers = <WebSocket>[];
      final live = HotelRealtime(
        base,
        ({required forceRefresh}) async {
          forced.add(forceRefresh);
          return 'token';
        },
        connect: (_) async {
          final (client, server) = fakes();
          servers.add(server);
          return client;
        },
      );
      final events = <HotelEvent>[];
      live.events.listen(events.add);
      time.flushMicrotasks();
      servers.single.close(4401);
      time.elapse(const Duration(seconds: 1));
      servers.last.close(4403);
      time.elapse(const Duration(minutes: 1));
      expect(forced, [false, true]);
      expect((events.last as LiveDisconnected).retrying, isFalse);
      live.close();
    });
  });

  test('Połączenie otwarte po wylogowaniu zamyka się bez wysłania tokena', () {
    fakeAsync((time) {
      final pending = Completer<WebSocket>();
      final (client, server) = fakes();
      final frames = <WebSocketEvent>[];
      server.events.listen(frames.add);
      final live = HotelRealtime(
        base,
        ({required forceRefresh}) async => 'token',
        connect: (_) => pending.future,
      );
      live.events.listen((_) => fail('Sesja już zamknięta'));
      time.flushMicrotasks();
      live.close();
      pending.complete(client);
      time.elapse(const Duration(minutes: 1));
      expect(frames, [CloseReceived(1000)]);
    });
  });
}
