# TIM – Hotel Booking System

## Praca nad frontendem

- Zacznij od [README.md](README.md) i [planu frontendu](client/PLAN.md). Przy kolejnych zadaniach zaznaczaj w planie ukończone i sprawdzone punkty.
- Aplikację rozwijaj we Flutterze w `client/`. Uwzględnij ekran telefonu i wersję webową uruchamianą na porcie 3000.
- `hotel-booking-system-production/` to projekt wzorcowy. Widoki Vaadin pokazują funkcje, a stare endpointy i HTTP Basic nie określają docelowego API.
- Przy braku backendu symuluj zdalne dane i zdarzenia. Zachowaj prawdziwą lokalną bazę SQLite dla zapisanych wyszukiwań także w trybie demonstracyjnym.
- Oddziel widoki od sesji, repozytoriów i obsługi zdarzeń. Docelowo używaj HTTP (REST) do odczytu i zapisu oraz WebSocket do powiadamiania o zmianach. Sprawdź komunikację między dwiema sesjami przez rzeczywiste połączenie WebSocket.
- Do logiki każdej funkcji dopisuj testy jednostkowe w `client/test/unit/`, uruchamiane bez sieci i backendu. Testy widgetów i integracyjne są uzupełnieniem.
- Po zmianach kodu uruchom w `client/` polecenia `flutter analyze` i `flutter test`. Po zmianie zależności wykonaj wcześniej `flutter pub get`.
