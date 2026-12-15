import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Od pustego panelu do rezerwacji i anulowania', (tester) async {
    final catalog = RoomCatalog.demo(DateTime.now());
    await tester.pumpWidget(
      MaterialApp(
        home: Dashboard(
          const DemoAccount('Ola', 'ola@example.com', Role.guest),
          catalog,
        ),
      ),
    );
    Future<void> tap(String label) async {
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Moje rezerwacje');
    expect(find.text('Nie masz jeszcze rezerwacji.'), findsOneWidget);
    await tap('Znajdź pokój');
    await tap('Rezerwuj');
    await tap('Potwierdź');
    expect(find.text('Potwierdzona'), findsOneWidget);
    await tap('Anuluj rezerwację');
    await tap('Tak, anuluj');
    expect(find.text('Anulowana'), findsOneWidget);
    await tap('Pokoje');
    expect(find.text('Dostępne pokoje · 4'), findsOneWidget);
  });
}
