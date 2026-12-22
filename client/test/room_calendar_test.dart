import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/admin_rooms_repository.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:hotel_booking_frontend/data/realtime/hotel_event.dart';
import 'package:hotel_booking_frontend/features/admin/room_form.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Edycja na telefonie – zmiana miesiąca i ponowienie bez utraty formularza',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final requests = <Map<String, String>>[];
      final events = StreamController<HotelEvent>.broadcast();
      addTearDown(events.close);
      final client = MockClient((request) async {
        final query = request.url.queryParameters;
        requests.add(query);
        if (requests.length == 2) return http.Response('', 503);
        return http.Response(
          jsonEncode({
            'roomNumber': 102,
            ...query,
            'occupiedNights': requests.length == 1 ? [query['from']] : [],
          }),
          200,
        );
      });
      final api = HotelApi(
        Uri.parse('https://hotel.example.com/api/'),
        client,
        () async => 'token',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: RoomFormScreen(
            updates: events.stream,
            original: const Room(102, RoomType.single, 220, 'Las'),
            numbers: const {102},
            repository: ApiAdminRoomsRepository(api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).last, 'Nowy opis');
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      expect(find.text('Zajęte noce · 1'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('1')).style!.decoration,
        TextDecoration.lineThrough,
      );
      expect(
        tester.widget<Text>(find.text('2')).style!.decoration,
        isNot(TextDecoration.lineThrough),
      );
      await tap(find.byTooltip('Następny miesiąc'));
      expect(requests[1]['from'], requests[0]['to']);
      expect(find.text('Zajęte noce · 1'), findsNothing);
      await tap(find.text('Spróbuj ponownie'));
      expect(requests[2], requests[1]);
      expect(find.text('Zajęte noce · 0'), findsOneWidget);
      await tap(find.byTooltip('Poprzedni miesiąc'));
      await tap(find.byTooltip('Odśwież dostępność'));
      expect(requests[3], requests.first);
      expect(requests[4], requests.first);
      final window = Stay(
        DateTime.parse(requests.first['from']!),
        DateTime.parse(requests.first['to']!),
      );
      events.add(AvailabilityChanged(101, window));
      await tester.pumpAndSettle();
      expect(requests, hasLength(5));
      events.add(AvailabilityChanged(102, window));
      await tester.pumpAndSettle();
      expect(requests[5], requests.first);
      expect(find.text('Nowy opis'), findsOneWidget);
    },
  );
}
