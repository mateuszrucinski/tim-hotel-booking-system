# Hotel Panorama – aplikacja Flutter

Uruchamianie, konfiguracja i logowanie przez Keycloak są opisane w [głównym README](../README.md#uruchomienie-frontendu-flutter), a zakres prac w [PLAN.md](PLAN.md). Konta testowe: [KONTA.md](KONTA.md).

W Docker Compose uruchom `docker compose up --build` z głównego katalogu repozytorium i otwórz [aplikację](http://localhost:3000). Aby uruchomić Fluttera z API poza Dockerem, uruchom w Compose tylko `docker compose up -d keycloak backend`.

Wymagany Flutter z Dartem 3.14 lub nowszym (np. Flutter 3.50).

```bash
flutter pub get
flutter run -d chrome --web-port=3000                                  # tryb demonstracyjny
flutter run -d chrome --web-port=3000 --dart-define=AUTH_MODE=keycloak # logowanie przez Keycloak
flutter analyze
flutter test
```

W trybie `demo` aplikacja działa bez serwera. W trybie `keycloak` oba panele gościa i wszystkie zakładki administratora korzystają z REST API. Dla `flutter run` domyślny adres to `http://localhost:8080/api/`. Można go zmienić przez `--dart-define=API_BASE_URL=https://hotel.example.com/api/`. W Dockerze przeglądarka używa `/api/` przez nginx.

### Sprawdzenie paneli gościa

1. Zaloguj się jako Anna. W zakładce „Pokoje” wybierz wolny pokój na jedną noc od dzisiaj i potwierdź rezerwację.
2. W „Moich rezerwacjach” sprawdź kod i kwotę. Po odświeżeniu strony pokój powinien zniknąć z wyników na ten termin.
3. Anuluj tę rezerwację i wróć do wyszukiwania. Pokój powinien być znów dostępny.
4. Zarezerwuj go ponownie. Wybierz „Zamelduj się”, potem „Wymelduj się”. Zakończony pobyt trafi do historii.

### Aktualizacje na żywo

W trybie `keycloak` Flutter otwiera jedno połączenie WebSocket po zalogowaniu lub przywróceniu sesji. Adres wynika z `API_BASE_URL`. Dla `http://localhost:8080/api/` jest to `ws://localhost:8080/api/ws`, a dla HTTPS aplikacja używa `wss://`. Tryb demo nie łączy się z serwerem.

Serwer [powiadamia o zmianach](../README.md#zmiany-na-żywo-websocket). Aplikacja pobiera aktualne dane przez REST i zachowuje filtry. Po utracie połączenia pojawia się komunikat, a ręczne odświeżanie nadal działa, jeśli API jest dostępne. Flutter ponawia połączenie po 1, 2, 4, 8, 16, a następnie co 30 sekund. Po ponownym połączeniu odświeża otwarte widoki. Wylogowanie zatrzymuje próby i zamyka połączenie.

Żeby sprawdzić aktualizacje w dwóch sesjach, otwórz aplikację w dwóch profilach przeglądarki, np. w zwykłym i prywatnym oknie.

1. Zaloguj się jako Anna i Jan. W obu oknach wyszukaj ten sam wolny pokój na ten sam termin.
2. Zarezerwuj pokój jako Anna. U Jana pokój powinien zniknąć z wyników bez odświeżania strony.
3. Anuluj rezerwację jako Anna. Pokój powinien wrócić na listę Jana.

Test `flutter test test/integration/websocket_test.dart` uruchamia lokalny serwer HTTP i WebSocket. Sprawdza też scenariusz, w którym Jan traci połączenie przed anulowaniem rezerwacji i odzyskuje je po zmianie.

### Waluta cen

Po zalogowaniu kliknij **PLN** w prawym górnym rogu i wybierz EUR, USD, GBP lub CHF. Wybór działa w panelach gościa i administratora do wylogowania lub przeładowania aplikacji. Menu pokazuje kurs i datę publikacji. Potwierdzenie rezerwacji zawiera również kwotę w złotych.

Kwoty w innych walutach są orientacyjne. Ceny pokoi, rezerwacje i limity zapisanych wyszukiwań pozostają w PLN. Administrator wpisuje cenę w złotych, a pod polem widzi jej przeliczenie.

Przy pierwszym wyborze obcej waluty aplikacja pobiera [tabelę A kursów średnich NBP](https://api.nbp.pl/api/exchangerates/tables/a/?format=json) bezpośrednio przez HTTPS. Zapytanie nie zawiera tokena hotelu ani danych rezerwacji. Przez godzinę kolejne wybory korzystają z tej samej tabeli. Jeśli pobranie się nie uda, ceny pozostają w dotychczasowej walucie i można wybrać „Ponów”. PLN działa bez połączenia z NBP.

### Zapisane wyszukiwania

W „Pokojach” ustaw daty, typ pokoju i cenę za noc. Kliknij „Zapisz wyszukiwanie” i wpisz nazwę. Po ponownym uruchomieniu otwórz „Zapisane”. Przycisk „Wyszukaj” przywraca filtry i odświeża ofertę. Dla minionego terminu aplikacja poprosi o nowe daty. Ołówek otwiera edycję filtrów i nazwy, a kosz pozwala usunąć wpis po potwierdzeniu.

SQLite przez Drift przechowuje kryteria lokalnie w tabeli `saved_searches`. Konta Keycloaka rozróżnia po `sub`, konta demo po adresie e-mail. Listy są osobne dla obu trybów. W przeglądarce wpisy są przypisane do profilu i adresu aplikacji wraz z portem. Usunięcie danych witryny kasuje wpisy. Wyszukiwania nie synchronizują się między urządzeniami.

W repozytorium znajdują się moduł `web/sqlite3.wasm` z wydania `sqlite3-3.9.3` i skompilowany worker Drift. Po aktualizacji SQLite pobierz zgodny moduł z wydania sqlite3.dart i sprawdź sumę SHA-256 z pliku `lib/src/hook/asset_hashes.dart` pakietu. Po zmianie Drift skompiluj worker z katalogu `client` i skopiuj plik JS do `web/`.

```bash
dart compile js -O4 --no-source-maps tool/drift_worker.dart -o .dart_tool/drift_worker.js
cp .dart_tool/drift_worker.js web/
```

### Zarządzanie pokojami

Zaloguj się jako administrator i otwórz „Pokoje”. Lista obejmuje wszystkie pokoje. Dostępność na dziś pochodzi z osobnego zapytania o najbliższą noc. Filtry numeru i typu działają na pobranej liście. Formularz API wymaga numeru od 1 do 9999, typu, ceny od 1 do 100 000 zł i opisu do 200 znaków. Cenę możesz wpisać z przecinkiem lub kropką.

Pod formularzem edycji pokoju znajduje się miesięczny kalendarz dostępności. Szare, przekreślone daty oznaczają zajęte noce, a zielone oznaczają wolne. Ramka wyróżnia dzisiejszą datę. Noc w dniu wyjazdu pozostaje wolna, jeśli nie zaczyna się wtedy kolejny pobyt. Strzałkami zmienisz miesiąc. Przycisk „Odśwież dostępność” ponawia odczyt bez utraty zmian w formularzu.

Po zapisaniu zmian w trybie `keycloak` oferta w otwartej zakładce „Pokoje” gościa odświeża się automatycznie. Usunięcie pokoju z aktywną rezerwacją lub trwającym pobytem jest zablokowane.

### Rezerwacje administratora

W zakładce „Rezerwacje” administrator widzi pobyty wszystkich gości. Możesz wyszukać gościa po imieniu, nazwisku lub e-mailu, wpisać kod rezerwacji albo numer pokoju i zawęzić wyniki według statusu oraz dni pobytu. Rozwiń kartę, żeby zobaczyć szczegóły i dostępne operacje. Kwota pochodzi z chwili rezerwacji.

Przed zameldowaniem można anulować rezerwację. Zameldowanie jest dostępne od dnia przyjazdu do dnia poprzedzającego wyjazd. Po zameldowaniu można wymeldować gościa, także przed planowanym końcem pobytu. Każda operacja wymaga potwierdzenia. Panel ponownie pobiera listę po operacji i po powiadomieniu o zmianie z innej sesji. Zachowuje filtry i rozwinięte szczegóły widocznych rezerwacji.

### Użytkownicy

W zakładce „Użytkownicy” administrator widzi konta gości i administratorów z Keycloaka, w tym osoby bez rezerwacji. Lista jest tylko do odczytu. Wyszukaj konto po imieniu, nazwisku lub e-mailu i przefiltruj wyniki według roli. „Odśwież użytkowników” pobiera aktualną listę z zachowaniem filtrów. Wyłączone konta mają oznaczenie na karcie.

„Zobacz rezerwacje” wyszukuje pobyty gościa po stałym ID, również po zmianie e-maila. Edytuj pole wyszukiwania lub wyczyść filtry, żeby przeglądać inne rezerwacje.

| Plik | Rola |
|---|---|
| `lib/app/config.dart` | Konfiguracja z `--dart-define` (tryb logowania, adres Keycloaka) |
| `lib/data/local/saved_searches.dart` | Schemat SQLite i operacje na wyszukiwaniach gościa |
| `lib/data/hotel_api.dart` | Wspólna obsługa żądań HTTP, tokenów i błędów |
| `lib/data/realtime/` | Połączenie WebSocket, odnowienie tokena, ponowienia i obsługa zdarzeń |
| `lib/data/nbp_exchange_rates.dart` | Pobieranie i przechowywanie kursów z [API NBP](https://api.nbp.pl/) |
| `lib/features/currency/` | Przełącznik walut, przeliczanie i formatowanie cen |
| `lib/data/admin_users_repository.dart` | Lista kont z API administratora lub lokalnego katalogu demo |
| `lib/data/admin_rooms_repository.dart` | Lista, dostępność i zarządzanie pokojami |
| `lib/data/api_guest_repository.dart` | Wyszukiwanie i rezerwowanie pokoi przez gościa |
| `lib/data/reservations_repository.dart` | Listy rezerwacji gościa i administratora oraz zmiany statusu pobytu |
| `lib/features/auth/session.dart` | Interfejs sesji i odczyt ról z tokena |
| `lib/features/auth/keycloak_session.dart` | Logowanie przez Keycloak (pakiet `oidc`) |
| `web/redirect.html` | Strona powrotu z Keycloaka na webie (z pakietu `oidc`, kopiować przy aktualizacji pakietu) |
