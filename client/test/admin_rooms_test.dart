import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/dashboard.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
    final inputs = find.byType(TextFormField);
    await tester.enterText(inputs.first, '90');
    await tester.enterText(inputs.at(1), '200');
    await tap(find.text('Zapisz'));
    expect(catalog.hasNumber(90), isTrue);
    await tap(find.byTooltip('Edytuj pokój 90'));
    await tester.enterText(inputs.at(1), '260');
    await tap(find.text('Zapisz'));
    expect(find.text('260 zł / noc'), findsOneWidget);
    await tap(find.byTooltip('Usuń pokój 90'));
    await tap(find.text('Usuń'));
    expect(catalog.hasNumber(90), isFalse);
  });
}
