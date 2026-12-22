# Plan frontendu – rezerwacje hotelowe

**Pierwsze demo** ma działać bez Spring Boota i Keycloaka. Gość zapisuje wyszukiwanie w SQLite, rezerwuje pokój i widzi kod w „Moich rezerwacjach”. Po anulowaniu pokój znów jest dostępny w tym terminie.

## Obowiązkowe wymagania i kryteria odbioru

| Wymaganie | Jak sprawdzimy realizację |
|---|---|
| Testy jednostkowe | `flutter test test/unit` przechodzi bez sieci, Spring Boota i Keycloaka. Testy obejmują reguły rezerwacji, zapisane wyszukiwania i obsługę zdarzeń. |
| SQLite/Room | Wybieramy SQLite. Po restarcie na telefonie i po odświeżeniu strony gość A może odtworzyć zapisane filtry. Gość B nie widzi wpisów A. |
| HTTP oraz WebSocket | W dwóch sesjach połączonych z tym samym serwerem rezerwacja przez HTTP w sesji A powoduje zdarzenie WebSocket i automatyczne odświeżenie dostępności w sesji B. |

## Punkt wyjścia

- [Główne README](../README.md) opisuje zakres aplikacji. Aplikacja startuje od formularza logowania. Konta demonstracyjne to `anna@example.com`, `jan@example.com` i `admin@example.com`. Wspólne hasło testowe to `demo123`.
- [RoomController we wzorcu](../hotel-booking-system-production/src/main/java/pl/mati/hotel_booking_system/controller/RoomController.java) udostępnia listy pokoi (`GET /api/room/rooms`, `GET /api/room/rooms/available`) i dodawanie pokoju (`POST /api/room`). Dostępność zależy tam od bieżącego stanu pokoju, bez dat pobytu.
- Docelowe API, format zdarzeń WebSocket i konfiguracja Keycloaka pozostają do uzgodnienia. Poniższe modele, reguły mocków i podział kodu to propozycja na start.

## 1. Szkielet aplikacji i mocki

- [x] Zastąpić licznik aplikacją z polskimi etykietami, wspólnym motywem i nawigacją. Na telefonie użyć dolnego paska, na szerokim ekranie bocznego menu. Zastąpić test licznika testem startu aplikacji.
- [ ] W `lib/app/` skonfigurować nawigację, sesję i wybór źródła danych. W `lib/features/` wydzielić moduły `auth`, `rooms`, `reservations` i `admin`. Umieścić wspólne dane testowe w `lib/data/mock/`.
- [ ] Zdefiniować modele pokoju (ID, typ, cena za noc, stan), rezerwacji (ID, kod, pokój, gość, daty, kwota, status) i użytkownika (ID, login, rola).
- [ ] Wydzielić interfejsy sesji oraz repozytoriów pokoi, rezerwacji i użytkowników. Na czas pierwszego demo symulować stan serwera w pamięci do restartu aplikacji. Zapisane wyszukiwania przechowywać osobno w SQLite.
- [ ] W `lib/data/realtime/` wydzielić źródło zdarzeń. W pierwszym demo emitować zdarzenia z mocków i umożliwić symulację zmiany dokonanej przez drugiego gościa. Ten sam kod obsługi zdarzeń wykorzystać później z WebSocket.
- [ ] Założyć `test/unit/` i dodać pierwsze testy przy implementacji reguł. Wstrzykiwać bieżącą datę, repozytoria i źródło zdarzeń, żeby testy dawały powtarzalne wyniki.
- [ ] Przygotować dwóch gości i administratora, pokoje typu `SINGLE`, `DOUBLE`, `SUITE` w różnych cenach oraz pobyty przeszłe, dzisiejsze i przyszłe względem daty uruchomienia.
- [x] Dodać logowanie e-mailem i hasłem i wylogowanie. Gość ma dostęp do „Pokoi” i „Moich rezerwacji”, administrator do panelu zarządzania.
- [x] Dodać rejestrację gościa z potwierdzeniem hasła i kontrolą zajętego adresu. Konta demonstracyjne utworzone w formularzu działają do restartu aplikacji.
- [ ] Sprawdzać rolę również przy bezpośrednim wejściu na adres ekranu.

## 2. Pierwsze demo – rezerwacja i anulowanie

- [x] **Wyszukiwarka** – wybrać przyjazd i wyjazd, opcjonalnie typ pokoju oraz cenę za noc od/do. Sprawdzać kolejność dat, nieujemne ceny i minimum ≤ maksimum. Dodać czyszczenie filtrów.
- [x] **Wyniki i szczegóły** – pokazać pokoje dostępne przez cały pobyt, typ, cenę za noc, liczbę nocy i koszt pobytu. Zachować filtry po powrocie do wyników.
- [x] **Potwierdzenie** – pokazać pokój, daty i kwotę. Zablokować ponowne wysłanie podczas zapisu. Po sukcesie pokazać kod i przejście do rezerwacji. Przy konflikcie odświeżyć wyniki z zachowaniem kryteriów.
- [x] **Moje rezerwacje** – pokazać tylko pobyty zalogowanego gościa, z podziałem na bieżące, przyszłe i historię. W szczegółach umożliwić anulowanie aktywnej rezerwacji po potwierdzeniu. Odświeżyć listę i dostępność.
- [ ] Dla list i formularzy obsłużyć ładowanie, brak wyników, błąd i ponowienie. W mockach umożliwić wymuszenie błędu i konfliktu terminu.

### SQLite – zapisane wyszukiwania

- [x] W `lib/data/local/` dodać wersjonowany schemat SQLite i repozytorium wyszukiwań. Biblioteka to [Drift dla Androida, iOS i web](https://drift.simonbinder.eu/platforms/). Dla Flutter Web przygotować [moduł SQLite w WebAssembly i skrypt workera](https://drift.simonbinder.eu/platforms/web/).
- [x] W tabeli `saved_searches` przechowywać ID wpisu, właściciela, nazwę, daty, typ pokoju i widełki cenowe. Rozdzielić wpisy według trybu i ID konta. Każdy odczyt, edycję i usunięcie ograniczyć do bieżącego właściciela.
- [x] Przy filtrach dodać „Zapisz wyszukiwanie” i „Zapisane”. Umożliwić odtworzenie, edycję i usunięcie wpisu. Przy nieaktualnych datach poprosić o nowy termin. Po odtworzeniu pobrać aktualne ceny i dostępność z repozytorium pokoi.

### Reguły dostępności w mockach

Liczymy noce w przedziale `[startDate, endDate)`. Wyjazd musi wypadać po przyjeździe. Rezerwacja od 10 do 12 maja zajmuje dwie noce. Kolejny gość może przyjechać 12 maja, ale nie 11 maja.

Przy wyszukiwaniu i ponownie przy zapisie sprawdzić, czy dla tego samego pokoju istnieje rezerwacja `ACTIVE` lub `CHECKED_IN`, dla której `start < istniejącyKoniec && koniec > istniejącyStart`. Anulowane pobyty nie blokują terminu. Po integracji o przyjęciu rezerwacji rozstrzyga serwer.

**Test odbioru** – gość A rezerwuje pokój, gość B nie widzi tego pokoju w kolidującym terminie ani cudzej rezerwacji na swoim koncie. Po anulowaniu przez A gość B może zarezerwować ten sam termin.

## 3. Zameldowanie i wymeldowanie

- [x] W szczegółach pokazać dozwolone akcje według statusu i dat pobytu. Na mockach umożliwić zameldowanie w dniu przyjazdu i wymeldowanie po zameldowaniu. Potwierdzić reguły czasowe z backendem.
- [x] Obsłużyć przejścia `ACTIVE → CHECKED_IN → CHECKED_OUT` i `ACTIVE → CANCELLED`. Po każdej akcji odświeżyć szczegóły, listę pobytów i dane pokoju. Zakończone i anulowane pobyty pozostawić w historii.

## 4. Panel administratora

- [x] **Pokoje** – lista, filtrowanie i usuwanie z potwierdzeniem. Obsłużyć odmowę usunięcia pokoju z bieżącymi lub przyszłymi rezerwacjami.
- [x] **Dodawanie i edycja pokoju** – wspólny ekran z unikalnym numerem, typem, ceną za noc i opisem wymaganym przez API (opcjonalnym w demo). Przy edycji wczytać dane i zablokować zmianę numeru. Po zapisie odświeżyć listę i wyświetlić potwierdzenie. Przy anulowaniu zachować filtry.
- [x] **Kalendarz dostępności w edycji pokoju** – miesięczny widok z `GET /api/rooms/{number}/availability`, wyszarzenie zajętych nocy, zmiana miesiąca i odświeżanie bez utraty zmian. Sprawdzono w przeglądarce dla pokoju 102.
- [x] **Rezerwacje** – lista wszystkich pobytów, wyszukiwanie po e-mailu gościa, kodzie lub numerze pokoju, filtry po dniach pobytu i statusie, szczegóły oraz anulowanie po potwierdzeniu.
- [ ] Uzgodnić możliwość zmiany terminu istniejącej rezerwacji przez administratora.
- [x] **Użytkownicy** – lista kont gości i administratorów tylko do odczytu, podgląd roli i stanu konta, wyszukiwanie po imieniu, nazwisku lub e-mailu, filtr roli i przejście do rezerwacji wybranego gościa.

## 5. Podłączanie backendu

Ustalenia można prowadzić równolegle z pierwszym demo. Podłączać kolejne funkcje po udostępnieniu ich przez backend.

| Obszar | Co uzgodnić i wdrożyć |
|---|---|
| Sesja | Logowanie, rejestracja i wylogowanie przez Keycloak. Ustalić realm, klienta, adresy powrotu dla web i mobile, źródło ról `GUEST` i `ADMIN` oraz obsługę wygaśnięcia sesji. |
| Pokoje | Uzgodnić parametry dat, typu i cen, format odpowiedzi, walutę oraz sposób zwracania kosztu pobytu. |
| Rezerwacje | Uzgodnić tworzenie, listę własnych pobytów, szczegóły, anulowanie, check-in i check-out. Potwierdzić nazwy statusów, format dat, strefę czasową hotelu i odpowiedź przy konflikcie terminu. |
| WebSocket | Flutter i backend korzystają z [protokołu opisanego w README](../README.md#zmiany-na-żywo-websocket). |
| Administrator | Zarządzanie pokojami i rezerwacjami oraz odczyt listy użytkowników. Ustalić format list i błędów. |

- [x] **Sesja przez Keycloak** – `--dart-define=AUTH_MODE=keycloak` (domyślnie `demo`). Logowanie i rejestracja (`prompt=create`) na stronie Keycloaka (pakiet `oidc`, Authorization Code + PKCE), rola z `realm_access.roles` w access tokenie, sesja przywracana po odświeżeniu, wylogowanie kończy sesję w Keycloaku. Realm `hotel`, klient `hotel-frontend`, adresy powrotu: web `<adres>/redirect.html`, mobile `pl.tim.hotel:/oauth2redirect`. Sprawdzone w przeglądarce z lokalnym Keycloakiem i backendem; na telefonie jeszcze nie.
- [x] **Flutter Web w lokalnym Docker Compose** – nginx serwuje aplikację na porcie `WEB_PORT` (domyślnie 3000) i przekazuje `/api/` do backendu. Na porcie 3001 sprawdzono logowanie przez Keycloak, powrót do panelu gościa i otwarcie formularza rejestracji.
- [x] **REST API gościa** – w trybie `keycloak` podłączyć wyszukiwanie pokoi, listę własnych rezerwacji, rezerwowanie, anulowanie, zameldowanie i wymeldowanie. Obsłużyć `API_BASE_URL` i błędy bez przełączania na dane demonstracyjne. Sprawdzone w przeglądarce z Keycloakiem i backendem.
- [x] **REST API pokoi administratora** – pobrać pełną listę oraz dostępność na dziś. Podłączyć dodawanie, edycję i usuwanie. Sprawdzono w przeglądarce zmianę ceny widoczną u gościa oraz odmowę usunięcia pokoju z aktywną rezerwacją.
- [x] **REST API rezerwacji administratora** – lista wszystkich pobytów, wyszukiwanie i filtrowanie, anulowanie, zameldowanie i wymeldowanie po potwierdzeniu. W dwóch sesjach przeglądarki sprawdzono, że po ponownym pobraniu danych gość widzi statusy zmienione przez administratora.
- [x] **REST API użytkowników** – lista kont z Keycloaka, wyszukiwanie i filtr roli, odświeżanie i przejście do rezerwacji po ID gościa. Sprawdzono dostęp administratora i odmowę dostępu dla gościa oraz bez tokena.
- [x] **Waluta cen** – przełącznik PLN, EUR, USD, GBP i CHF w obu panelach. W Firefoksie na porcie 3000 sprawdzono pobranie tabeli A z NBP, zmianę waluty bez kolejnego zapytania, limity zapisanych wyszukiwań i kwotę w PLN przy potwierdzaniu rezerwacji.
- [x] Adres WebSocket wynika z `API_BASE_URL`. Źródło zdarzeń w `lib/data/realtime/` obsługuje uwierzytelnienie i odnowienie tokena na tym samym połączeniu.
- [ ] Obsłużyć błędy walidacji, brak sesji, brak uprawnień, brak zasobu, konflikt i utratę połączenia. Sprawdzić dostęp z przeglądarki na porcie 3000 oraz z urządzenia mobilnego.
- [x] Zaktualizować [README klienta](README.md) o uruchamianie obu trybów, konfigurację i scenariusze demonstracyjne.

### HTTP i WebSocket – aktualizacja otwartych ekranów

- [x] Przez HTTP pobierać dane i wykonywać operacje, w tym rezerwację, anulowanie, zameldowanie i wymeldowanie. O wyniku operacji decyduje odpowiedź serwera. WebSocket sygnalizuje, które dane pobrać ponownie.
- [x] Po zdarzeniu `availabilityChanged` z ID pokoju i zakresem dat odświeżyć przez HTTP wyniki dla kolidującego terminu, zachowując filtry. Nie rozsyłać danych gościa ani kodu rezerwacji.
- [x] Po zdarzeniu `reservationChanged` odświeżyć „Moje rezerwacje”, otwarte szczegóły i listę administratora odpowiednio do uprawnień. Serwer kieruje zdarzenie tylko do właściciela i uprawnionych administratorów.
- [x] Po utracie połączenia zachować działanie HTTP, pokazać przerwę w aktualizacjach i ponawiać połączenie z rosnącym odstępem. Po powrocie wznowić subskrypcje i pobrać aktualne dane. Przy wylogowaniu zamknąć połączenie i anulować ponowienia.
- [x] Po zdarzeniu `roomChanged` odświeżyć ofertę gościa i listę administratora. Aktualizować kalendarz dla wybranego pokoju bez utraty zmian w formularzu.
- [x] Przygotować [test dwóch sesji](test/integration/websocket_test.dart) ze wspólnym stanem, lokalnym HTTP i prawdziwym WebSocketem. Scenariusz sprawdzono również z backendem Spring Boot, H2 i testowym dekoderem tokenów.

## 6. Weryfikacja każdego etapu

- [ ] **Testy jednostkowe domeny** – sprawdzić filtry, liczenie nocy i kwot, kolizje i sąsiadujące terminy, izolację kont oraz dozwolone i zabronione przejścia statusów.
- [x] **Testy jednostkowe zapisanych wyszukiwań** – z atrapą repozytorium sprawdzić walidację, wybór konta i odtworzenie filtrów po upływie terminu. Osobno przetestować zapis, odczyt po ponownym otwarciu, edycję i usuwanie w rzeczywistej testowej bazie SQLite.
- [x] **Testy jednostkowe zdarzeń** – na kontrolowanym strumieniu sprawdzić parsowanie, odświeżenie dla właściwego terminu, zignorowanie obcego zakresu dat, ponowne połączenie i zatrzymanie aktualizacji po wylogowaniu.
- [x] **Test integracyjny HTTP i WebSocket** – otworzyć te same wyniki w dwóch sesjach. Po rezerwacji przez A pokój znika u B bez ręcznego odświeżania. Odłączyć WebSocket u B, anulować pobyt u A i sprawdzić powrót pokoju po ponownym połączeniu B.
- [ ] Testami widgetów objąć nawigację według roli, formularze, komunikaty błędów i blokadę podwójnego zapisu. Sprawdzić ręcznie układ na telefonie i w przeglądarce.
- [ ] Powtórzyć test odbioru, zameldowanie, wymeldowanie i zmianę ceny przez administratora najpierw na mockach, potem z API.

Polecenia z katalogu `client/` zgodne ze sposobem uruchamiania opisanym w głównym README

```bash
flutter pub get
flutter analyze
flutter test
flutter build web
flutter run -d web-server --web-port=3000
```
