import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/auth/account.dart';
import '../../features/rooms/catalog.dart';
import '../hotel_api.dart' show apiDate;

class SavedSearch {
  SavedSearch({
    this.id,
    required String name,
    required this.stay,
    this.type,
    required this.min,
    this.max,
  }) : name = name.trim() {
    if (this.name.isEmpty ||
        this.name.length > 60 ||
        stay.nights > 30 ||
        min < 0 ||
        (max != null && max! < min)) {
      throw ArgumentError('Nieprawidłowe kryteria wyszukiwania.');
    }
  }

  final int? id;
  final String name;
  final Stay stay;
  final RoomType? type;
  final int min;
  // Brak górnego limitu pozostaje otwarty także po zmianie cennika.
  final int? max;

  bool expired(DateTime now) =>
      stay.start.isBefore(DateTime(now.year, now.month, now.day));
}

abstract interface class SavedSearches {
  Future<List<SavedSearch>> list();
  Future<void> save(SavedSearch search);
  Future<void> remove(int id);
}

class SearchDatabase extends GeneratedDatabase {
  SearchDatabase(super.executor);

  static final local = SearchDatabase(
    driftDatabase(
      name: 'panorama_searches',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.base.resolve('sqlite3.wasm'),
        driftWorker: Uri.base.resolve('drift_worker.js'),
        onResult: (result) {
          if (result.chosenImplementation ==
              WasmStorageImplementation.inMemory) {
            throw StateError('Brak trwałej pamięci przeglądarki.');
          }
        },
      ),
    ),
  );

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      await customStatement('''
        CREATE TABLE saved_searches (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          mode TEXT NOT NULL,
          user_id TEXT NOT NULL,
          name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 60),
          check_in TEXT NOT NULL,
          check_out TEXT NOT NULL CHECK(check_out > check_in),
          room_type TEXT,
          min_price INTEGER NOT NULL CHECK(min_price >= 0),
          max_price INTEGER CHECK(max_price >= min_price)
        )
      ''');
      await customStatement(
        'CREATE INDEX searches_owner ON saved_searches(mode, user_id, id)',
      );
    },
  );
}

class SqliteSavedSearches implements SavedSearches {
  SqliteSavedSearches(this.account, [this._database]);

  final Account account;
  final SearchDatabase? _database;
  SearchDatabase get _db => _database ?? SearchDatabase.local;

  static const _scope = 'mode = ? AND user_id = ?';

  List<Variable> get _owner {
    final demo = account is DemoAccount;
    final id = demo ? account.email.trim().toLowerCase() : account.id;
    if (account.role != Role.guest || id == null || id.trim().isEmpty) {
      throw StateError('Brak identyfikatora gościa.');
    }
    return [Variable(demo ? 'demo' : 'keycloak'), Variable(id)];
  }

  @override
  Future<List<SavedSearch>> list() async {
    final rows = await _db
        .customSelect(
          'SELECT * FROM saved_searches WHERE $_scope ORDER BY id DESC',
          variables: _owner,
        )
        .get();
    return rows.map((row) {
      final type = row.readNullable<String>('room_type');
      return SavedSearch(
        id: row.read<int>('id'),
        name: row.read<String>('name'),
        stay: Stay(
          DateTime.parse(row.read<String>('check_in')),
          DateTime.parse(row.read<String>('check_out')),
        ),
        type: type == null ? null : RoomType.values.byName(type),
        min: row.read<int>('min_price'),
        max: row.readNullable<int>('max_price'),
      );
    }).toList();
  }

  @override
  Future<void> save(SavedSearch search) async {
    final values = [
      Variable(search.name),
      Variable(apiDate(search.stay.start)),
      Variable(apiDate(search.stay.end)),
      Variable<String>(search.type?.name),
      Variable(search.min),
      Variable<int>(search.max),
      ..._owner,
    ];
    if (search.id == null) {
      await _db.customInsert('''
        INSERT INTO saved_searches
          (name, check_in, check_out, room_type, min_price, max_price, mode, user_id)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ''', variables: values);
    } else {
      final count = await _db.customUpdate(
        '''
        UPDATE saved_searches SET name = ?, check_in = ?, check_out = ?,
          room_type = ?, min_price = ?, max_price = ?
        WHERE $_scope AND id = ?
      ''',
        variables: [...values, Variable(search.id!)],
      );
      if (count != 1) throw StateError('Nie znaleziono wyszukiwania.');
    }
  }

  @override
  Future<void> remove(int id) async {
    final count = await _db.customUpdate(
      'DELETE FROM saved_searches WHERE $_scope AND id = ?',
      variables: [..._owner, Variable(id)],
    );
    if (count != 1) throw StateError('Nie znaleziono wyszukiwania.');
  }
}
