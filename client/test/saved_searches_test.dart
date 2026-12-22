import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/guest_repository.dart';
import 'package:hotel_booking_frontend/data/local/saved_searches.dart';
import 'package:hotel_booking_frontend/features/currency/price_format.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';
import 'package:hotel_booking_frontend/features/rooms/search.dart';
import 'package:material_ui/material_ui.dart';

class MemorySearches implements SavedSearches {
  SavedSearch? item;
  @override
  Future<List<SavedSearch>> list() async => [?item];
  @override
  Future<void> save(SavedSearch search) async {
    if (item != null) expect(search.id, 1);
    item = SavedSearch(
      id: 1,
      name: search.name,
      stay: search.stay,
      min: search.min,
      max: search.max,
      type: search.type,
    );
  }

  @override
  Future<void> remove(int id) async {
    expect(id, 1);
    item = null;
  }
}

void main() {
  testWidgets('Zapisane limity pozostają w PLN po zmianie waluty', (
    tester,
  ) async {
    final catalog = RoomCatalog.demo(DateTime.now());
    final repo = MemorySearches();
    final rooms = DemoGuestRepository(catalog, 'a');
    Future<void> show(PriceFormat prices) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RoomSearch(
              repository: rooms,
              savedSearches: repo,
              onBook: null,
              priceFormat: prices,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(PriceFormat.foreign(Currency.usd, 4.1351, DateTime(2026)));
    final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
    const range = RangeValues(0, 400);
    slider.onChanged!(range);
    slider.onChangeEnd!(range);
    await tester.pumpAndSettle();
    expect(find.textContaining('0,00 – 96,73 USD'), findsOneWidget);
    await tester.tap(find.text('Zapisz wyszukiwanie'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Weekend');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapisz'));
    await tester.pumpAndSettle();
    expect(repo.item!.max, 400);

    await tester.tap(find.text('Zapisane'));
    await tester.pumpAndSettle();
    expect(find.textContaining('96,73 USD / noc'), findsOneWidget);
    await tester.tap(find.text('Wyszukaj'));
    await tester.pumpAndSettle();
    await show(const PriceFormat.pln());
    expect(find.textContaining('0 – 400 zł'), findsOneWidget);
    expect(find.text('Dostępne pokoje · 3'), findsOneWidget);
  });

  testWidgets('Zapis, odtworzenie i edycja filtrów na telefonie', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    final catalog = RoomCatalog.demo(now);
    final repo = MemorySearches();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoomSearch(
            repository: DemoGuestRepository(catalog, 'a'),
            savedSearches: repo,
            onBook: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Wszystkie'));
    await tap(find.text('Apartament').last);
    await tap(find.text('Zapisz wyszukiwanie').first);
    await tester.enterText(find.byType(TextFormField), 'Wyjazd');
    await tester.pumpAndSettle();
    await tap(find.text('Zapisz'));
    expect(repo.item!.type, RoomType.suite);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(find.text('Wyczyść filtry'));
    catalog.saveRoom(const Room(555, RoomType.suite, 900, 'Taras'));
    await tap(find.text('Zapisane'));
    await tap(find.text('Wyszukaj'));
    expect(find.text('Dostępne pokoje · 2'), findsOneWidget);
    expect(find.text('Apartament · 555'), findsOneWidget);
    await tap(find.text('Zapisane'));
    await tap(find.byTooltip('Edytuj Wyjazd'));
    await tap(find.text('Zapisz zmiany'));
    await tester.enterText(find.byType(TextFormField), 'Urlop');
    await tester.pumpAndSettle();
    await tap(find.text('Zapisz'));
    expect(repo.item!.name, 'Urlop');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(find.text('Zapisane'));
    await tap(find.byTooltip('Usuń Urlop'));
    await tap(find.text('Usuń'));
    expect(find.text('Nie masz zapisanych wyszukiwań.'), findsOneWidget);
  });
}
