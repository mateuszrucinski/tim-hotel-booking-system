# Hotel Panorama – aplikacja Flutter

Uruchamianie, konfiguracja i logowanie przez Keycloak są opisane w [głównym README](../README.md#uruchomienie-frontendu-flutter), a zakres prac w [PLAN.md](PLAN.md). Konta testowe: [KONTA.md](KONTA.md).

Wymagany Flutter z Dartem 3.14 lub nowszym (np. Flutter 3.50).

```bash
flutter pub get
flutter run -d chrome --web-port=3000                                  # tryb demonstracyjny
flutter run -d chrome --web-port=3000 --dart-define=AUTH_MODE=keycloak # logowanie przez Keycloak
flutter analyze
flutter test
```

| Plik | Rola |
|---|---|
| `lib/app/config.dart` | Konfiguracja z `--dart-define` (tryb logowania, adres Keycloaka) |
| `lib/features/auth/session.dart` | Interfejs sesji i odczyt ról z tokena |
| `lib/features/auth/keycloak_session.dart` | Logowanie przez Keycloak (pakiet `oidc`) |
| `web/redirect.html` | Strona powrotu z Keycloaka na webie (z pakietu `oidc`, kopiować przy aktualizacji pakietu) |
