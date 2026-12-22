import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/admin_rooms_repository.dart';
import 'package:hotel_booking_frontend/data/hotel_api.dart';
import 'package:hotel_booking_frontend/data/realtime/hotel_event.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/features/admin/room_form.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Panel administratora reaguje na cenę i dostępność na dziś', (
    tester,
  ) async {
    final events = StreamController<HotelEvent>.broadcast();
    addTearDown(events.close);
    final today = DateUtils.dateOnly(DateTime.now());
    final stay = Stay(today, DateUtils.addDaysToDate(today, 1));
    const room = Room(101, RoomType.single, 220, 'Las');
    final catalog = RoomCatalog([room]);
    await tester.pumpWidget(
      MaterialApp(
        home: Dashboard(DemoAccount.admin, catalog, updates: events.stream),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dziś wolny'), findsOneWidget);
    const changed = Room(101, RoomType.single, 350, 'Las');
    expect(catalog.saveRoom(changed, original: room), isTrue);
    events.add(const RoomChanged(101));
    await tester.pumpAndSettle();
    expect(find.text('350 zł / noc'), findsOneWidget);
    catalog.reserve('jan@example.com', changed, stay);
    events.add(AvailabilityChanged(101, stay));
    await tester.pumpAndSettle();
    expect(find.text('Dziś zarezerwowany'), findsOneWidget);
  });

  testWidgets('Administrator dodaje, edytuje i usuwa pokój na telefonie', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final catalog = RoomCatalog.demo(DateTime.now());
    await tester.pumpWidget(
      MaterialApp(home: Dashboard(DemoAccount.admin, catalog)),
    );
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Dodaj pokój'));
    expect(find.byType(RoomFormScreen), findsOneWidget);
    expect(find.text('Nowy pokój'), findsOneWidget);
    expect(find.text('Dostępność pokoju'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    final inputs = find.byType(TextFormField);
    await tester.enterText(inputs.first, '90');
    await tester.enterText(inputs.at(1), '200');
    await tap(find.text('Zapisz'));
    expect(catalog.hasNumber(90), isTrue);
    await tap(find.byTooltip('Edytuj pokój 90'));
    expect(find.byType(RoomFormScreen), findsOneWidget);
    expect(find.text('Edycja pokoju 90'), findsOneWidget);
    expect(find.text('Dostępność pokoju'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.widget<TextFormField>(inputs.first).initialValue, '90');
    expect(
      tester.widget<TextField>(find.byType(TextField).first).readOnly,
      isTrue,
    );
    expect(find.text('200'), findsOneWidget);
    await tester.enterText(inputs.at(1), '260');
    await tap(find.text('Zapisz'));
    expect(find.text('260 zł / noc'), findsOneWidget);
    expect(find.text('Zapisano zmiany w pokoju 90.'), findsOneWidget);
    await tap(find.byTooltip('Usuń pokój 90'));
    await tap(find.text('Usuń'));
    expect(catalog.hasNumber(90), isFalse);
  });

  testWidgets(
    'Edycja wczytuje dane pokoju i zapisuje tylko zatwierdzone zmiany',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const original = Room(401, RoomType.suite, 640, 'Balkon');
      final catalog = RoomCatalog([original]);
      await tester.pumpWidget(
        MaterialApp(home: Dashboard(DemoAccount.admin, catalog)),
      );
      await tester.pumpAndSettle();
      final edit = find.widgetWithIcon(IconButton, Icons.edit_outlined);
      final remove = find.widgetWithIcon(IconButton, Icons.delete_outline);
      final actionsTop = tester.getTopLeft(edit).dy;
      expect(
        actionsTop,
        greaterThan(tester.getBottomLeft(find.text('Dziś wolny')).dy),
      );
      expect(tester.getTopLeft(remove).dy, actionsTop);
      expect(
        tester.getTopLeft(edit).dx,
        tester.getTopLeft(find.text('Balkon')).dx,
      );
      final description = find.byType(TextFormField).last;
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Apartament'), findsOneWidget);
      expect(find.text('Balkon'), findsOneWidget);
      await tester.enterText(description, 'Taras');
      await tester.tap(find.text('Anuluj'));
      await tester.pumpAndSettle();
      expect(catalog.rooms.single, same(original));

      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Balkon'), findsOneWidget);
      await tester.tap(find.text('Apartament'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dwuosobowy').last);
      await tester.pumpAndSettle();
      await tester.enterText(description, 'Widok na ogród');
      await tester.tap(find.text('Zapisz'));
      await tester.pumpAndSettle();
      expect(find.text('Pokój 401 · Dwuosobowy'), findsOneWidget);
      expect(find.text('Widok na ogród'), findsOneWidget);
      expect(catalog.rooms.single.price, 640);
    },
  );

  testWidgets('Błędy formularza i zapis pokoju przy aktywnym filtrze', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final catalog = RoomCatalog.demo(DateTime.now());
    await tester.pumpWidget(
      MaterialApp(home: Dashboard(DemoAccount.admin, catalog)),
    );
    await tester.enterText(find.byType(TextField), '101');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dodaj pokój'));
    await tester.pumpAndSettle();

    final inputs = find.byType(TextFormField);
    await tester.enterText(inputs.first, '101');
    await tester.enterText(inputs.at(1), '0');
    await tester.tap(find.text('Zapisz'));
    await tester.pumpAndSettle();
    expect(find.text('Ten numer jest już zajęty.'), findsOneWidget);
    expect(find.textContaining('Podaj cenę od 1'), findsOneWidget);
    expect(catalog.rooms, hasLength(6));

    await tester.enterText(inputs.first, '99');
    await tester.tap(find.text('Jednoosobowy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apartament').last);
    await tester.pumpAndSettle();
    await tester.enterText(inputs.at(1), '760');
    await tester.enterText(inputs.last, '  Widok na las  ');
    await tester.tap(find.text('Zapisz'));
    await tester.pumpAndSettle();
    expect(find.text('Dodano pokój 99.'), findsOneWidget);
    expect(find.text('Pokój 99 · Apartament'), findsOneWidget);
    expect(find.text('760 zł / noc'), findsOneWidget);
    expect(find.text('Widok na las'), findsOneWidget);
    expect(catalog.rooms, hasLength(7));
  });

  testWidgets('Anulowanie i powrót zachowują filtr bez dodawania pokoju', (
    tester,
  ) async {
    final catalog = RoomCatalog.demo(DateTime.now());
    await tester.pumpWidget(
      MaterialApp(home: Dashboard(DemoAccount.admin, catalog)),
    );
    await tester.enterText(find.byType(TextField), '101');
    await tester.pumpAndSettle();
    for (final button in [find.text('Anuluj'), find.byType(BackButton)]) {
      await tester.tap(find.text('Dodaj pokój'));
      await tester.pumpAndSettle();
      final inputs = find.byType(TextFormField);
      await tester.enterText(inputs.first, '400');
      await tester.enterText(inputs.at(1), '220');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(catalog.hasNumber(400), isFalse);
      expect(find.text('101'), findsOneWidget);
      expect(find.text('Pokoje · 1'), findsOneWidget);
    }
  });

  testWidgets(
    'Panel API zachowuje formularz po błędzie, odświeża listę i zgłasza blokadę usunięcia',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final rooms = <Map<String, dynamic>>[];
      var posts = 0;
      final client = MockClient((req) async {
        if (req.method == 'GET') return http.Response(jsonEncode(rooms), 200);
        if (req.method == 'POST') {
          if (++posts == 1) {
            return http.Response.bytes(
              utf8.encode('{"detail":"Numer zajęty."}'),
              409,
            );
          }
          rooms.add(jsonDecode(req.body));
          return http.Response(jsonEncode(rooms.single), 201);
        }
        return http.Response.bytes(
          utf8.encode('{"detail":"Pokój ma rezerwacje."}'),
          409,
        );
      });
      final api = HotelApi(
        Uri.parse('https://hotel.example.com/api/'),
        client,
        () async => 'token',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Dashboard(
            DemoAccount.admin,
            RoomCatalog.demo(DateTime.now()),
            adminRooms: ApiAdminRoomsRepository(api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pokoje · 0'), findsOneWidget);
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Dodaj pokój'));
      final inputs = find.byType(TextFormField);
      await tester.enterText(inputs.first, '91');
      await tester.enterText(inputs.at(1), '230,99');
      await tap(find.text('Zapisz'));
      expect(find.text('Podaj opis pokoju.'), findsOneWidget);
      expect(posts, 0);
      await tester.enterText(inputs.last, 'Balkon');
      await tap(find.text('Zapisz'));
      expect(find.text('Numer zajęty.'), findsOneWidget);
      expect(find.text('Balkon'), findsOneWidget);
      expect(find.text('230,99'), findsOneWidget);
      await tester.enterText(inputs.first, '92');
      await tap(find.text('Zapisz'));
      expect(find.text('230,99 zł / noc'), findsOneWidget);
      await tap(find.byTooltip('Usuń pokój 92'));
      await tap(find.text('Usuń'));
      expect(find.text('Pokój ma rezerwacje.'), findsOneWidget);
      expect(find.text('Pokój 92 · Jednoosobowy'), findsOneWidget);
    },
  );
}
