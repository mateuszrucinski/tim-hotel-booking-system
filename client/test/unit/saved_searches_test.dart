import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/data/local/saved_searches.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';

void main() {
  final dates = Stay(DateTime(2028, 2, 29), DateTime(2028, 3, 2));
  final search = SavedSearch(
    name: "  Wypad 'Łódź'  ",
    stay: dates,
    type: RoomType.suite,
    min: 220,
    max: 510,
  );
  test('Walidacja filtrów i terminu względem dnia przyjazdu', () {
    expect(search.expired(DateTime(2028, 2, 29, 23)), isFalse);
    expect(search.expired(DateTime(2028, 3, 1)), isTrue);
    expect(
      () => SavedSearch(name: ' ', stay: dates, min: 0),
      throwsArgumentError,
    );
    expect(
      () => SavedSearch(name: 'x', stay: dates, min: 80, max: 60),
      throwsArgumentError,
    );
    expect(
      () => SavedSearch(
        name: 'x',
        stay: Stay(DateTime(2028), DateTime(2028, 2)),
        min: 0,
      ),
      throwsArgumentError,
    );
  });

  test(
    'SQLite zachowuje filtry po zamknięciu pliku, edycji i usunięciu',
    () async {
      final dir = await Directory.systemTemp.createTemp('panorama');
      final file = File('${dir.path}/test.sqlite');
      SearchDatabase open() => SearchDatabase(NativeDatabase(file));
      var db = open();
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      await SqliteSavedSearches(DemoAccount.anna, db).save(search);
      await db.close();
      db = open();
      final repo = SqliteSavedSearches(DemoAccount.anna, db);
      final entry = (await repo.list()).single;
      expect(entry.name, "Wypad 'Łódź'");
      expect(entry.stay.start, dates.start);
      expect(entry.stay.end, dates.end);
      expect(entry.type, RoomType.suite);
      expect(entry.min, 220);
      expect(entry.max, 510);
      await repo.save(
        SavedSearch(id: entry.id, name: 'Nowe', stay: dates, min: 0),
      );
      final changed = (await repo.list()).single;
      expect(changed.name, 'Nowe');
      expect(changed.type, isNull);
      expect(changed.max, isNull);
      await repo.remove(entry.id!);
      expect(await repo.list(), isEmpty);
    },
  );

  test('Odczyt i zapis wyłącznie w obrębie konta i trybu', () async {
    final db = SearchDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final anna = SqliteSavedSearches(DemoAccount.anna, db);
    await anna.save(search);
    final entry = (await anna.list()).single;
    for (final account in [
      DemoAccount.jan,
      const Account(
        'Anna',
        'anna@example.com',
        Role.guest,
        id: 'anna@example.com',
      ),
    ]) {
      final other = SqliteSavedSearches(account, db);
      expect(await other.list(), isEmpty);
      await expectLater(other.save(entry), throwsStateError);
      await expectLater(other.remove(entry.id!), throwsStateError);
    }
    expect(await anna.list(), hasLength(1));
    await expectLater(
      SqliteSavedSearches(const Account('Anna', 'a', Role.guest), db).list(),
      throwsStateError,
    );
  });
}
