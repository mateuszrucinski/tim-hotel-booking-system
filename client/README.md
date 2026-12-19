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

W trybie `demo` aplikacja działa bez serwera. W trybie `keycloak` panele gościa korzystają z REST API. Dla `flutter run` domyślny adres to `http://localhost:8080/api/`. Można go zmienić przez `--dart-define=API_BASE_URL=https://hotel.example.com/api/`. W Dockerze przeglądarka używa `/api/` przez nginx. Panel administratora pozostaje demonstracyjny.

### Sprawdzenie paneli gościa

1. Zaloguj się jako Anna. W zakładce „Pokoje” wybierz wolny pokój na jedną noc od dzisiaj i potwierdź rezerwację.
2. W „Moich rezerwacjach” sprawdź kod i kwotę. Po odświeżeniu strony pokój powinien zniknąć z wyników na ten termin.
3. Anuluj tę rezerwację i wróć do wyszukiwania. Pokój powinien być znów dostępny.
4. Zarezerwuj go ponownie. Wybierz „Zamelduj się”, potem „Wymelduj się”. Zakończony pobyt trafi do historii.

Listy odświeżają się po wejściu w zakładkę i przyciskiem „Odśwież”. Backend przechowuje rezerwacje do restartu procesu.

| Plik | Rola |
|---|---|
| `lib/app/config.dart` | Konfiguracja z `--dart-define` (tryb logowania, adres Keycloaka) |
| `lib/data/api_guest_repository.dart` | Zapytania do API pokoi i rezerwacji gościa |
| `lib/features/auth/session.dart` | Interfejs sesji i odczyt ról z tokena |
| `lib/features/auth/keycloak_session.dart` | Logowanie przez Keycloak (pakiet `oidc`) |
| `web/redirect.html` | Strona powrotu z Keycloaka na webie (z pakietu `oidc`, kopiować przy aktualizacji pakietu) |
