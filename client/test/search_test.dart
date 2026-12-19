import 'package:hotel_booking_frontend/data/guest_repository.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/rooms/search.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Filtr typu, reset i kalendarz', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoomSearch(
            repository: DemoGuestRepository(
              RoomCatalog.demo(DateTime.now()),
              'anna@example.com',
            ),
            onBook: (_, _) {},
          ),
        ),
        locale: Locale('pl'),
        supportedLocales: [Locale('pl')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dostępne pokoje · 4'), findsOneWidget);
    await tester.tap(find.text('Wszystkie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apartament').last);
    await tester.pumpAndSettle();
    expect(find.text('Dostępne pokoje · 1'), findsOneWidget);
    await tester.tap(find.text('Wyczyść filtry'));
    await tester.pumpAndSettle();
    expect(find.text('Dostępne pokoje · 4'), findsOneWidget);
    expect(find.text('Wszystkie'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Termin pobytu'), findsOneWidget);
  });
}
