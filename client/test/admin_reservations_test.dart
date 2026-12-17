import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label).last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<RoomCatalog> openPanel(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final catalog = RoomCatalog.demo(DateTime.now());
  await tester.pumpWidget(
    MaterialApp(
      home: Dashboard(DemoAccount.admin, catalog),
      locale: const Locale('pl'),
      supportedLocales: const [Locale('pl')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  );
  await tester.pumpAndSettle();
  await tap(tester, 'Rezerwacje');
  expect(find.text('Rezerwacje · 5'), findsOneWidget);
  return catalog;
}

void expectReservationHeader(WidgetTester tester, String room, String status) {
  final tile = find.byType(ExpansionTile);
  final roomRect = tester.getRect(
    find.descendant(of: tile, matching: find.text(room)),
  );
  final label = find.descendant(of: tile, matching: find.text(status));
  final badge = tester.getRect(
    find.ancestor(of: label, matching: find.byType(Container)).first,
  );
  expect(badge.center.dy, closeTo(roomRect.center.dy, 1));
  expect(badge.left - roomRect.right, closeTo(10, 1));
  final arrow = tester.getCenter(
    find.descendant(of: tile, matching: find.byIcon(Icons.expand_more)),
  );
  expect(arrow.dx, greaterThan(badge.right));
  expect(arrow.dy, closeTo(tester.getCenter(tile).dy, 1));
}

void main() {
  testWidgets('Telefon – szczegóły i potwierdzenie anulowania pobytu', (
    tester,
  ) async {
    final catalog = await openPanel(tester, const Size(375, 740));
    final booking = catalog.forAdmin(DemoAccount.admin).first;
    await tester.enterText(find.byType(TextField), booking.code);
    await tester.pumpAndSettle();
    expect(find.text(booking.owner), findsOneWidget);
    expectReservationHeader(tester, 'Pokój 102', 'Bieżąca');
    final chevron = find.byIcon(Icons.expand_more);
    await tester.ensureVisible(chevron);
    await tester.pumpAndSettle();
    await tester.tap(chevron);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RotationTransition>(
            find.ancestor(
              of: chevron,
              matching: find.byType(RotationTransition),
            ),
          )
          .turns
          .value,
      0.5,
    );
    expect(find.text('Liczba nocy: 2 · 210 zł / noc'), findsOneWidget);
    expect(find.text('420 zł'), findsOneWidget);
    await tap(tester, 'Anuluj rezerwację');
    await tap(tester, 'Wróć');
    expect(booking.cancelled, isFalse);
    await tap(tester, 'Anuluj rezerwację');
    await tap(tester, 'Tak, anuluj');
    expect(find.text('Anulowana'), findsOneWidget);
    expect(find.text('Anuluj rezerwację'), findsNothing);
    expect(catalog.available(booking.room, booking.stay), isTrue);
    await tap(tester, 'Pokoje');
    await tester.enterText(find.byType(TextField), '102');
    await tester.pumpAndSettle();
    expect(find.text('Dziś wolny'), findsOneWidget);
  });

  testWidgets('Szeroki ekran – filtry, brak wyników i zakończony pobyt', (
    tester,
  ) async {
    await openPanel(tester, const Size(1280, 800));
    await tester.enterText(find.byType(TextField), 'JAN@');
    await tester.pumpAndSettle();
    expect(find.text('Rezerwacje · 2'), findsOneWidget);
    await tap(tester, 'Wszystkie');
    await tap(tester, 'Zakończona');
    expect(
      find.text('Brak rezerwacji spełniających kryteria.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Rezerwacje · 1'), findsOneWidget);
    expectReservationHeader(tester, 'Pokój 301', 'Zakończona');
    await tap(tester, 'HP-1004');
    expect(find.text('Salon • taras z widokiem na góry'), findsOneWidget);
    expect(find.text('Anuluj rezerwację'), findsNothing);
    await tap(tester, 'Wyczyść filtry');
    expect(find.text('Rezerwacje · 5'), findsOneWidget);
    await tap(tester, 'Dni pobytu');
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    final inputs = find.descendant(
      of: find.byType(DateRangePickerDialog),
      matching: find.byType(TextField),
    );
    final dates = MaterialLocalizations.of(tester.element(inputs.first));
    final today = dates.formatCompactDate(DateTime.now());
    await tester.enterText(inputs.first, today);
    await tester.enterText(inputs.last, today);
    await tap(tester, 'Wybierz');
    expect(find.text('Rezerwacje · 2'), findsOneWidget);
    expect(find.text('HP-1001'), findsOneWidget);
    expect(find.text('HP-1003'), findsOneWidget);
    await tap(tester, 'Wyczyść filtry');
    expect(find.text('Rezerwacje · 5'), findsOneWidget);
  });
}
