import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Rejestracja i logowanie nowego gościa', (tester) async {
    await tester.pumpWidget(const HotelApp());
    Future<void> tap(String label) async {
      final button = label == 'Zarejestruj się'
          ? find.textContaining(label)
          : find.text(label);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tap('Zarejestruj się');
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ola Kot');
    await tester.enterText(fields.at(1), 'ola@example.com');
    await tester.enterText(fields.at(2), 'test1234');
    await tester.enterText(fields.at(3), 'inne');
    await tap('Utwórz konto');
    expect(find.text('Hasła muszą być takie same.'), findsOneWidget);
    await tester.enterText(fields.at(3), 'test1234');
    await tap('Utwórz konto');
    await tester.enterText(fields.last, 'test1234');
    await tap('Zaloguj się');
    expect(find.text('Ola Kot'), findsOneWidget);
  });
  testWidgets('Walidacja i odrzucenie błędnego hasła', (tester) async {
    await tester.pumpWidget(const HotelApp());
    await tester.tap(find.text('Zaloguj się'));
    await tester.pumpAndSettle();
    expect(find.text('Wpisz hasło.'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).first,
      'anna@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'inne');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Nieprawidłowy e-mail lub hasło.'), findsOneWidget);
  });
  for (final mobile in [true, false]) {
    testWidgets('Logowanie i wylogowanie – mobile=$mobile', (tester) async {
      await tester.binding.setSurfaceSize(
        mobile ? const Size(375, 740) : const Size(1280, 800),
      );
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const HotelApp());
      expect(find.text('Adres e-mail'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        mobile ? 'anna@example.com' : 'admin@example.com',
      );
      await tester.enterText(find.byType(TextFormField).last, 'demo123');
      await tester.pumpAndSettle();
      final button = find.text('Zaloguj się');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Użytkownicy'), mobile ? findsNothing : findsOneWidget);
      expect(
        find.text('Moje rezerwacje'),
        mobile ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.byTooltip('Wyloguj'));
      await tester.pumpAndSettle();
      expect(find.text('Adres e-mail'), findsOneWidget);
    });
  }
}
