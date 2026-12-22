# TIM – Hotel Booking System

## Opis projektu

Aplikacja umożliwia klientom hotelu założenie konta i przeglądanie dostępnych pokoi z filtrowaniem po typie pokoju i przedziale cenowym. Klient może zarezerwować wybrany pokój na określony termin, sprawdzić swoje rezerwacje, zrobić zameldowanie i wymeldowanie (check-in/check-out) oraz anulować rezerwację. System pilnuje stanu pokoi (dostępny, zarezerwowany, zajęty), żeby nie dało się zarezerwować tego samego pokoju dwa razy w tym samym terminie. Administrator może dodawać, edytować i usuwać pokoje oraz zarządzać rezerwacjami i przeglądać listę użytkowników.

## Stack technologiczny

| Warstwa | Technologia |
|---|---|
| Baza danych backendu | PostgreSQL |
| Lokalna baza aplikacji Flutter | SQLite |
| Komunikacja aplikacji z backendem | HTTP (REST) i WebSocket |
| Backend | Spring Boot (Spring Data JPA, Flyway, PostgreSQL Driver, Rest Repositories, Spring Web, Spring Security, Lombok) |
| Aplikacja mobilna | Flutter |
| Autoryzacja | Keycloak |

## Wymagania projektowe frontendu

- **Testy jednostkowe** mają obejmować logikę rezerwacji, obsługę lokalnych danych i reakcje na zdarzenia. Muszą działać bez uruchamiania backendu.
- **SQLite/Room** – we Flutterze wybieramy SQLite. Gość ma móc zapisać wyszukiwanie i odtworzyć filtry po ponownym uruchomieniu aplikacji.
- **HTTP i WebSocket** – aplikacja pobiera dane i wysyła operacje przez REST. Przez WebSocket otrzymuje powiadomienia o zmianach dostępności pokoi i statusów rezerwacji, aby odświeżać otwarte widoki.

[Plan frontendu](client/PLAN.md) zawiera etapy wdrożenia i kryteria odbioru tych wymagań.

---

## Projekt wzorcowy (`hotel-booking-system-production/`)

W katalogu `hotel-booking-system-production/` leży wcześniejszy projekt, na którym się wzorujemy. To Spring Boot 3.4 (Java 21) z UI w **Vaadin**, bazą **H2 w pamięci** i własnym logowaniem przez **Spring Security** (login + hasło w bazie). Domena jest prawie taka sama jak w naszym projekcie, więc dużą część backendu da się przenieść.

### Co tam jest

**Model danych (`entity/`, `util/`)**
- `Room`: id, typ (`RoomType`: SINGLE / DOUBLE / SUITE), cena, stan (`RoomState`: AVAILABLE / RESERVED / OCCUPIED).
- `HotelUser`: id, login, hasło (BCrypt), rola (`UserRole`: GUEST / ADMIN).
- `GuestRoom` (rezerwacja): kod rezerwacji, opłacona, liczba nocy, data rezerwacji, flagi i daty check-in / check-out, relacje do gościa i pokoju.

**Repozytoria (`repository/`)**: Spring Data JPA:
- `RoomRepository.findAllByState(...)`,
- `UserRepository.findByLogin(...)`,
- `GuestRoomRepository`: aktywne rezerwacje gościa, rezerwacje danego pokoju, wyszukiwanie rezerwacji do check-in / check-out.

**Serwisy (`service/`)**: logika biznesowa:
- `RoomService`: CRUD pokoi, lista dostępnych, **filtrowanie po typie i przedziale cenowym**, zmiana stanu pokoju.
- `GuestRoomService`: rezerwacja pokoju (zmiana stanu na RESERVED + generowanie kodu), lista rezerwacji gościa, **check-in / check-out**, usuwanie rezerwacji, lista wszystkich rezerwacji.
- `UserService`: lista użytkowników / gości / adminów, zapis i usuwanie.

**Bezpieczeństwo (`configuration/SecurityConfig.java`, `security/`)**
- Spring Security z rolami `ROLE_GUEST` / `ROLE_ADMIN`, `@EnableMethodSecurity` + `@PreAuthorize` na endpointach.
- Osobny `SecurityFilterChain` dla `/api/**` (HTTP Basic, bez CSRF) i dla konsoli H2.
- `UserDetailsServiceImpl` / `UserDetailsImpl` ładują użytkownika z bazy, hasła są szyfrowane BCryptem.
- Rejestracja nowego konta (`views/RegisterView.java`) z walidacją unikalności loginu.

**REST API (`controller/RoomController.java`)**
- `GET /api/room/rooms`: wszystkie pokoje (GUEST, ADMIN),
- `GET /api/room/rooms/available`: dostępne pokoje (GUEST, ADMIN),
- `POST /api/room`: dodanie pokoju (ADMIN).

**Widoki Vaadin (`views/`)**: strona gościa (lista i filtrowanie pokoi, moje rezerwacje, rezerwacja, check-in/out) i panel admina (pokoje, użytkownicy, rezerwacje).

**Pozostałe**
- `InitData` + `initUsers`: dane startowe (8 pokoi, konta `admin` / `guest` / `guest-student`).
- Testy: jednostkowe `RoomServiceTest`, `GuestRoomServiceTest`; MVC `RoomControllerTest` (w tym test 403 dla nie-admina).
- `Dockerfile`: wieloetapowy build (Maven → JRE 21).

### Co możemy wziąć i jak

| Element ze wzorca | Co robimy | Uwagi |
|---|---|---|
| Encje `Room`, `HotelUser`, `GuestRoom` + enumy | ✅ Bierzemy, rozszerzamy | `GuestRoom` trzeba rozszerzyć o **datę od / datę do** (patrz niżej). |
| Repozytoria JPA | ✅ Bierzemy prawie 1:1 | Dopisać zapytanie o kolizję terminów. |
| `RoomService` (CRUD, filtrowanie) | ✅ Bierzemy | Filtrowanie przenieść do zapytania w bazie zamiast `stream().filter()`. |
| `GuestRoomService` (rezerwacja, check-in/out) | ✅ Bierzemy jako bazę | Dodać walidację terminu, anulowanie przez gościa i transakcje (`@Transactional`). |
| `UserService` | ✅ Bierzemy | Część zarządzania kontami przejmie Keycloak. |
| `RoomController` + `@PreAuthorize` | ✅ Wzór dla REST API | Trzeba dopisać brakujące endpointy (rezerwacje, użytkownicy, check-in/out). |
| Testy serwisów i kontrolera | ✅ Bierzemy jako szablon | Do rozbudowy razem z nową logiką. |
| `Dockerfile` | ✅ Bierzemy | Usunąć profil `production` Vaadina; dodać `docker-compose` z PostgreSQL i Keycloakiem. |
| `SecurityConfig` (form login + HTTP Basic) | 🔄 Zamieniamy | Backend jako **OAuth2 Resource Server** z JWT z Keycloaka; mapowanie ról z tokena na `ROLE_GUEST` / `ROLE_ADMIN`. |
| `UserDetailsServiceImpl`, hasła w bazie, `RegisterView` | 🔄 Zamieniamy | Logowanie i rejestracja przez Keycloak; w bazie trzymamy tylko powiązanie użytkownika (`keycloakId` / `sub`) z rezerwacjami. |
| H2 + `ddl-auto=update` | 🔄 Zamieniamy | **PostgreSQL + Flyway** (migracje `V1__init.sql` itd.), `ddl-auto=validate`. |
| `InitData` (dane w kodzie) | 🔄 Zamieniamy | Dane startowe jako migracja Flyway (np. `V2__seed_rooms.sql`). |
| Widoki Vaadin (`views/`) | ❌ Nie bierzemy | UI robimy we **Flutterze**; widoki są tylko podglądem, jakie ekrany i akcje są potrzebne. |

### Czego brakuje względem naszych wymagań

1. **Rezerwacja na termin.** Wzorzec ma tylko jeden globalny stan pokoju (`RoomState`), bez dat. Trzeba dodać `startDate` / `endDate` w rezerwacji i sprawdzać nakładanie się terminów (zapytanie w repozytorium + walidacja w serwisie, najlepiej też ograniczenie w bazie), żeby nie dało się zarezerwować tego samego pokoju dwa razy w tym samym terminie.
2. **Anulowanie rezerwacji przez klienta.** Teraz usuwać rezerwacje może tylko admin. Lepiej dodać status rezerwacji (np. `ACTIVE`, `CANCELLED`, `CHECKED_IN`, `CHECKED_OUT`) zamiast fizycznego usuwania.
3. **Pełne REST API dla aplikacji mobilnej.** Dziś logika jest wołana bezpośrednio z widoków Vaadina. Potrzebujemy endpointów m.in. do: filtrowania pokoi, rezerwacji, „moich rezerwacji”, check-in/out, anulowania, CRUD pokoi, przeglądania użytkowników i zarządzania rezerwacjami (admin). Do tego DTO zamiast zwracania encji i globalny `@ControllerAdvice` do obsługi błędów (np. `RoomNotFoundException` → 404).
4. **Integracja z Keycloakiem.** Realm, klient dla aplikacji Flutter, role `GUEST` / `ADMIN`, konfiguracja `spring-boot-starter-oauth2-resource-server`.
5. **Spójność stanu pokoju.** Zmiany stanu pokoju i rezerwacji powinny dziać się w jednej transakcji w serwisie, a nie w widoku (dziś np. check-in zmienia stan pokoju w `ReservationRoomDetailsView`).
6. **Rest Repositories (Spring Data REST)** są w naszym stacku. Można ich użyć do prostego CRUD-a admina, a logikę rezerwacji zostawić w zwykłych kontrolerach.
7. **WebSocket.** Backend powinien po zatwierdzeniu zmian wysyłać zdarzenia o dostępności pokoi i zmianach rezerwacji. Zdarzenia dotyczące konkretnej rezerwacji mogą otrzymać wyłącznie jej właściciel i uprawnieni administratorzy.

### Propozycja podziału pracy

- **Backend – domena i baza:** encje + migracje Flyway, PostgreSQL w `docker-compose`, logika rezerwacji z terminami.
- **Backend – API i bezpieczeństwo:** kontrolery REST, DTO, obsługa błędów, integracja z Keycloakiem, testy.
- **Keycloak:** konfiguracja realmu, klientów i ról (eksport realmu do repo, żeby każdy mógł go zaimportować).
- **Flutter:** ekrany klienta (logowanie, lista pokoi z filtrami, rezerwacja, moje rezerwacje, check-in/out, anulowanie) i panel admina.

### Uruchomienie projektu wzorcowego

```bash
cd hotel-booking-system-production
./mvnw spring-boot:run
```

Aplikacja wystartuje na `http://localhost:8080`. Konta testowe: `admin` / `123`, `guest` / `456`. Konsola H2 jest pod `/h2-console`.

## Backend (`backend/`) i Keycloak

Docelowy backend to Spring Boot 4.2 (Java 21) w `backend/`, bez UI. Działa jako **OAuth2 Resource Server**: nie ma ekranu logowania ani haseł, przyjmuje tylko żądania z nagłówkiem `Authorization: Bearer <access token>`, który wystawia Keycloak.

### Struktura kodu

Klasy w `backend/src/main/java/pl/tim/hotel/` są podzielone według warstw:

| Folder | Co zawiera |
|---|---|
| `controller` | endpointy REST |
| `service` | reguły biznesowe i odczyt kont z Keycloaka |
| `repository` | dostęp do danych: PostgreSQL (`Jpa…`, `SpringData…`) i pamięć (`InMemory…`) |
| `entity` | tabele bazy (encje JPA) |
| `model` | obiekty, na których pracują serwisy, np. `Room`, `Reservation` |
| `dto` | dane przyjmowane i zwracane przez API |
| `event` | zdarzenia wewnętrzne zgłaszane po zmianie danych |
| `websocket` | połączenia i powiadomienia `/api/ws` |
| `security` | role z tokena i zalogowany użytkownik |
| `exception` | błędy API i ich format |
| `config` | konfiguracja Springa i dane przykładowe |

### Jak działa logowanie

1. Aplikacja Flutter otwiera stronę logowania Keycloaka (Authorization Code + PKCE, klient `hotel-frontend`). Rejestracja nowego konta też odbywa się na tej stronie.
2. Po zalogowaniu Keycloak zwraca aplikacji **access token** (JWT) z rolami użytkownika w claimie `realm_access.roles`.
3. Aplikacja dołącza token do każdego żądania do API.
4. Backend sprawdza podpis tokena kluczem publicznym Keycloaka (JWKS), wystawcę (`iss`), odbiorcę (`aud = hotel-api`) i ważność. Potem `KeycloakRoleConverter` zamienia role realmu `GUEST` / `ADMIN` na `ROLE_GUEST` / `ROLE_ADMIN`, więc działają `hasRole('ADMIN')` i `@PreAuthorize`.
5. Użytkownika identyfikuje claim `sub` (stałe ID z Keycloaka). Po nim wiążemy rezerwacje z gościem.

Realm `hotel` jest w repo ([`keycloak/import/hotel-realm.json`](keycloak/import/hotel-realm.json)) i importuje się sam przy starcie kontenera. Zawiera role `GUEST` i `ADMIN` (nowe konta dostają `GUEST`), klientów `hotel-frontend` (aplikacja), `hotel-swagger` (przycisk *Authorize* w Swagger UI) i `hotel-dev` (tylko do testów z curl/Postmana) oraz konta z [client/KONTA.md](client/KONTA.md) (`anna@example.com`, `jan@example.com`, `admin@example.com`, hasło `demo123`). Konta mają w realmie stałe ID, żeby przykładowe rezerwacje w backendzie należały do Anny i Jana.

Do odczytu kont backend używa klienta `hotel-directory` z kontem serwisowym. Frontend przekazuje do backendu token zalogowanego administratora. Sekret klienta jest dostępny wyłącznie po stronie serwera. Zarządzanie rolami, hasłami i blokowaniem kont pozostaje w konsoli Keycloaka.

**Istniejący realm** nie zostanie nadpisany przy imporcie. Aby zachować konta, dodaj w realmie `hotel` poufnego klienta OpenID Connect `hotel-directory` z włączonym kontem serwisowym i wyłączonymi przepływami logowania użytkownika. Dodaj opcjonalny zakres klienta `kc-admin-api`, przypisz kontu serwisowemu rolę klienta `realm-management` o nazwie `view-users` i ustaw w backendzie `HOTEL_DIRECTORY_SECRET` zgodny z sekretem klienta. Przy zmianie sekretu zaktualizuj oba miejsca.

**Uwaga na dane lokalne.** Odtworzenie kontenera Keycloaka w lokalnym Compose usuwa konta dodane po imporcie. Restart backendu usuwa zmiany pokoi i rezerwacji. Po zmianach konfiguracji `docker compose up --build` może odtworzyć oba kontenery.

### Uruchomienie

Z głównego katalogu repozytorium uruchom Flutter Web, Keycloak i backend. Docker zbuduje frontend bez lokalnej instalacji Fluttera.

```bash
docker compose up --build
```

- **Aplikacja** – [http://localhost:3000](http://localhost:3000). Użyj adresu z `localhost`, który jest zarejestrowany w Keycloaku.
- Keycloak: `http://localhost:8180` (konsola admina: `admin` / `admin`)
- API: `http://localhost:8080`
- **Swagger UI: `http://localhost:8080/swagger-ui.html`** – opis wszystkich endpointów; *Authorize* loguje przez Keycloak, potem *Try it out* wywołuje API z tokenem.

Kontener `web` czeka na gotowość Keycloaka. Nginx serwuje aplikację przez HTTP i przekazuje żądania `/api/` do backendu. Logowanie i rejestracja działają przez Keycloak. Oba panele gościa oraz wszystkie trzy zakładki administratora korzystają z REST API.

Jeśli port 3000 zajmuje lokalny Flutter, uruchom `WEB_PORT=3001 docker compose up --build` i otwórz [http://localhost:3001](http://localhost:3001). Możesz też zapisać `WEB_PORT=3001` w pliku `.env`. Wybierz port przed pierwszym uruchomieniem. Zmiana portu powoduje odtworzenie lokalnego kontenera Keycloaka i utratę kont dodanych po imporcie.

Po zmianach we frontendzie lub zmianie `KC_HOSTNAME` przebuduj obraz poleceniem `docker compose up -d --build web`. Jeśli ustawiasz `WEB_PORT` w poleceniu, podawaj go przy każdym uruchomieniu.

Backend lokalnie (np. z IDE), z Keycloakiem z Dockera:

```bash
docker compose up keycloak
cd backend
./mvnw spring-boot:run
```

Testy backendu nie wymagają Keycloaka: `cd backend && ./mvnw test`.

### REST API

Pełny opis (pola, przykłady, kody błędów) jest w Swagger UI i pod `/v3/api-docs` (OpenAPI 3). Skrót:

| Metoda i adres | Kto | Co robi |
|---|---|---|
| `GET /api/me` | każdy zalogowany | dane z tokena i role |
| `GET /api/rooms?checkIn=&checkOut=&type=&minPrice=&maxPrice=` | GUEST, ADMIN | pokoje; z terminem tylko wolne przez cały pobyt |
| `GET /api/rooms/{number}` | GUEST, ADMIN | jeden pokój |
| `GET /api/rooms/{number}/availability?from=&to=` | GUEST, ADMIN | zajęte terminy pokoju do kalendarza: `occupied` (pobyty) i `occupiedNights` (noce do wyszarzenia), okno `[from, to)` do 366 dni, bez danych gości |
| `GET /api/reservations` | GUEST, ADMIN | moje rezerwacje |
| `POST /api/reservations` | GUEST, ADMIN | rezerwacja `{roomNumber, checkIn, checkOut}` → `201` + `Location` |
| `GET /api/reservations/{code}` | właściciel, ADMIN | jedna rezerwacja (cudza daje `404`) |
| `PUT /api/reservations/{code}/dates` | właściciel, ADMIN | zmiana terminu `{checkIn, checkOut}` przed zameldowaniem, w tym samym pokoju; kwota liczona po cenie za noc z chwili rezerwacji |
| `POST /api/reservations/{code}/cancel` | właściciel, ADMIN | anulowanie przed zameldowaniem |
| `POST /api/reservations/{code}/check-in` | właściciel, ADMIN | zameldowanie, od dnia przyjazdu do dnia przed wyjazdem |
| `POST /api/reservations/{code}/check-out` | właściciel, ADMIN | wymeldowanie zameldowanego gościa |
| `GET /api/admin/users` | ADMIN | konta hotelowe z Keycloaka, również bez rezerwacji (ID, nazwa, e-mail, rola, aktywność konta) |
| `GET /api/admin/reservations?status=&roomNumber=` | ADMIN | wszystkie rezerwacje |
| `GET /api/ws` (WebSocket) | GUEST, ADMIN | powiadomienia o zmianach, patrz [niżej](#zmiany-na-żywo-websocket) |
| `POST /api/admin/rooms`, `PUT`/`DELETE /api/admin/rooms/{number}` | ADMIN | dodawanie, edycja, usuwanie pokoi |

Stany rezerwacji: `ACTIVE → CHECKED_IN → CHECKED_OUT` albo `ACTIVE → CANCELLED`. Daty w formacie `RRRR-MM-DD`; `checkOut` to dzień wyjazdu, więc tego dnia pokój może zarezerwować kolejny gość. Cena (`pricePerNight`, `totalPrice`) w PLN; kwota rezerwacji nie zmienia się po zmianie cennika, tylko po zmianie liczby nocy.

**Błędy** mają zawsze ten sam format (`application/problem+json`), także `401` i `403`:

```json
{
  "status": 409,
  "title": "Konflikt",
  "detail": "Pokój 201 jest już zajęty w wybranym terminie.",
  "code": "ROOM_UNAVAILABLE",
  "instance": "/api/reservations"
}
```

`detail` można pokazać użytkownikowi, `code` służy do obsługi w kodzie aplikacji. Przy błędach walidacji (`code: VALIDATION_FAILED`) jest też `errors` z komunikatem dla każdego pola, np. `{"checkIn": "Podaj datę przyjazdu."}`.

### Zmiany na żywo (WebSocket)

Adres: `ws://localhost:8080/api/ws` (przez nginx `ws://localhost:3000/api/ws`, na serwerze `wss://<domena>/api/ws`). WebSocket mówi tylko, **co** się zmieniło; aktualne dane aplikacja pobiera przez REST API.

1. Po połączeniu aplikacja wysyła token (ma na to 10 s). Idzie w wiadomości, bo przeglądarka nie doda nagłówka `Authorization` do WebSocketu, a adres z tokenem trafiałby do logów:

   ```json
   {"type": "authenticate", "token": "<access token>"}
   ```

2. Serwer odpowiada `{"type": "authenticated", "expiresAt": "2027-01-10T08:05:00Z"}`. Wtedy aplikacja powinna pobrać aktualne dane, bo mogły się zmienić, gdy nie była połączona.
3. Przed `expiresAt` (token żyje 5 minut) aplikacja wysyła `authenticate` z odświeżonym tokenem. Połączenie zostaje otwarte.

| Zdarzenie | Kto dostaje | Kiedy |
|---|---|---|
| `{"type": "roomChanged", "roomNumber": 201, "change": "UPDATED"}` | każdy zalogowany | administrator dodał (`CREATED`), zmienił (`UPDATED`) lub usunął (`DELETED`) pokój |
| `{"type": "availabilityChanged", "roomNumber": 201, "from": "2027-03-01", "to": "2027-03-04"}` | każdy zalogowany | termin `[from, to)` został zajęty lub zwolniony; zmiana terminu daje dwa zdarzenia (stary i nowy) |
| `{"type": "reservationChanged", "code": "HP-1001"}` | właściciel i administratorzy | nowa rezerwacja, zmiana terminu, anulowanie, zameldowanie, wymeldowanie |

Zdarzenia wychodzą dopiero po zapisaniu zmiany w bazie. Kolejność zdarzeń nie jest gwarantowana.

| Kod zamknięcia | Znaczenie | Co robi aplikacja |
|---|---|---|
| `4401` | brak tokena, token niepoprawny albo wygasł | odświeża token i łączy się ponownie |
| `4403` | konto bez roli hotelowej albo token innego użytkownika | nie ponawia z tym tokenem |
| `1007` | nieznana wiadomość | błąd w aplikacji |
| inne | przerwa w połączeniu lub restart serwera | ponawia z rosnącym odstępem |

Połączyć się mogą tylko strony z `CORS_ALLOWED_ORIGINS` (inne dostają `403`) oraz aplikacje mobilne, które nie wysyłają nagłówka `Origin`. Lista połączeń jest w pamięci jednego backendu, więc przy kilku instancjach trzeba by dodać wspólny kanał, np. `LISTEN/NOTIFY` w PostgreSQL.

### Sprawdzenie z curl

```bash
TOKEN=$(curl -s -d client_id=hotel-dev -d grant_type=password \
  -d username=anna@example.com -d password=demo123 \
  http://localhost:8180/realms/hotel/protocol/openid-connect/token | jq -r .access_token)

curl -H "Authorization: Bearer $TOKEN" http://localhost:8080/api/me
curl -H "Authorization: Bearer $TOKEN" http://localhost:8080/api/reservations
curl -H "Authorization: Bearer $TOKEN" "http://localhost:8080/api/rooms?checkIn=2027-03-01&checkOut=2027-03-04"
curl -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"roomNumber": 201, "checkIn": "2027-03-01", "checkOut": "2027-03-04"}' \
  http://localhost:8080/api/reservations
curl -H "Authorization: Bearer $TOKEN" http://localhost:8080/api/admin/reservations   # 403 – Anna nie jest adminem
```

Bez tokena API zwraca `401`, z tokenem bez wymaganej roli `403`.

### Dane: pamięć dziś, baza danych później

Pokoje i rezerwacje są na razie **w pamięci** – znikają po restarcie, a przy starcie backend wczytuje te same przykładowe dane co tryb demonstracyjny aplikacji Flutter. Logika (wolne terminy, kto co może, zmiany stanu) jest w serwisach `RoomService` i `ReservationService` i nie zależy od sposobu przechowywania. Serwisy korzystają tylko z interfejsów:

- [`RoomRepository`](backend/src/main/java/pl/tim/hotel/repository/RoomRepository.java) – pokoje,
- [`ReservationRepository`](backend/src/main/java/pl/tim/hotel/repository/ReservationRepository.java) – rezerwacje.

Żeby przejść na PostgreSQL, wystarczy dopisać ich implementacje (encje JPA, repozytoria Spring Data, migracje Flyway) i ustawić `APP_STORAGE` na inną wartość niż `memory` – wtedy wersje w pamięci (`InMemory…Repository`) się wyłączą, a serwisy, kontrolery i testy API zostaną bez zmian. Przy bazie warto, żeby zapis rezerwacji był w transakcji z blokadą albo ograniczeniem w bazie, które nie dopuści dwóch nakładających się rezerwacji tego samego pokoju.

### Konfiguracja (zmienne środowiskowe backendu)

| Zmienna | Domyślnie | Opis |
|---|---|---|
| `KEYCLOAK_ISSUER_URI` | `http://localhost:8180/realms/hotel` | Musi być równy claimowi `iss`, czyli publicznemu adresowi Keycloaka. |
| `KEYCLOAK_JWK_SET_URI` | `<issuer>/protocol/openid-connect/certs` | Skąd pobrać klucze publiczne. W Dockerze adres wewnętrzny `http://keycloak:8080/...`. |
| `KEYCLOAK_BASE_URL` | `http://localhost:8180` | Adres Keycloaka dla backendu, w Compose `http://keycloak:8080` (na serwerze z dopiskiem `/auth`). |
| `HOTEL_DIRECTORY_SECRET` | `local-demo-directory` lokalnie | Wspólny sekret klienta `hotel-directory` i backendu. Na serwerze ustaw własną wartość w `.env` przed importem realmu. |
| `KEYCLOAK_AUDIENCE` | `hotel-api` | Wymagany odbiorca tokena. |
| `CORS_ALLOWED_ORIGINS` | `http://localhost:3000` | Adresy frontendu (lista po przecinku). |
| `APP_STORAGE` | `memory` | Gdzie są pokoje i rezerwacje; `memory` = w pamięci. |
| `APP_DEMO_DATA` | `true` | Przykładowe pokoje i rezerwacje przy starcie. |
| `API_DOCS_ENABLED` | `true` | Swagger UI i `/v3/api-docs` (na serwerze wyłączone). |

Na serwerze te wartości ustawia `docker-compose.prod.yml` na podstawie `PUBLIC_URL` (patrz [Wdrożenie na serwer](#wdrożenie-na-serwer)).

### Dane dla aplikacji Flutter

| Parametr | Wartość |
|---|---|
| Issuer / discovery | lokalnie `http://localhost:8180/realms/hotel`, na serwerze `PUBLIC_URL/auth/realms/hotel` |
| Client ID | `hotel-frontend` (publiczny, bez sekretu, PKCE `S256`) |
| Redirect URI (web) | `<adres aplikacji>/redirect.html` (w realmie dozwolone `http://localhost:3000/*` i `PUBLIC_URL/*`) |
| Redirect URI (mobile) | `pl.tim.hotel:/oauth2redirect` (schemat ustawiony w `client/android/app/build.gradle.kts`) |
| Role | `realm_access.roles` w access tokenie: `GUEST` lub `ADMIN` |

Logowanie we Flutterze obsługuje pakiet [`oidc`](https://pub.dev/packages/oidc) (`client/lib/features/auth/keycloak_session.dart`). Rejestracja to ta sama ścieżka z parametrem `prompt=create`, więc Keycloak od razu pokazuje formularz zakładania konta.

## Wdrożenie na serwer

`docker-compose.prod.yml` uruchamia cztery kontenery. Na zewnątrz wystawiony jest tylko nginx, a całość działa pod jednym adresem `PUBLIC_URL`:

| Kontener | Rola |
|---|---|
| `web` (nginx) | HTTPS; serwuje Flutter Web (`/`), przekazuje `/api/` do backendu i `/auth/` do Keycloaka |
| `backend` | Spring Boot (Resource Server) |
| `keycloak` | Keycloak w trybie produkcyjnym (`start`), dane w PostgreSQL |
| `postgres` | PostgreSQL 18 z bazami `keycloak` i `hotel` (ta druga czeka na JPA/Flyway w backendzie) |

Jeden adres dla aplikacji, API i logowania oznacza brak CORS, jeden certyfikat i jeden obraz frontendu pod dowolną domeną (aplikacja liczy adres Keycloaka względem własnego adresu).

1. Skopiuj `.env.prod` do `.env`, ustaw `PUBLIC_URL` (np. `https://hotel.example.com`) i wygeneruj hasła (lub wstrzyknij je przez GitHub Actions). Dla środowiska lokalnego gotowe wartości znajdują się w `.env.local` (`docker compose --env-file .env.local up --build`).
2. Umieść certyfikat TLS w `deploy/certs/fullchain.pem` i `deploy/certs/privkey.pem` (np. z Let's Encrypt / certbot; katalog jest w `.gitignore`).
3. Uruchom:

   ```bash
   docker compose -f docker-compose.prod.yml up -d --build
   ```

- Aplikacja: `PUBLIC_URL`, konsola Keycloaka: `PUBLIC_URL/auth/admin` (konto z `KC_ADMIN_*`).
- Realm importuje się tylko przy pierwszym starcie (pusta baza). Potem zmiany robi się w konsoli Keycloaka.
- Przed prawdziwym udostępnieniem usuń konta demonstracyjne i wyłącz klienta `hotel-dev` (logowanie hasłem bez przeglądarki).

**Lokalny test wersji produkcyjnej** – samopodpisany certyfikat i port 8443 (przeglądarka pokaże ostrzeżenie o certyfikacie):

```bash
mkdir -p deploy/certs
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj "/CN=localhost" \
  -addext "subjectAltName=DNS:localhost" \
  -keyout deploy/certs/privkey.pem -out deploy/certs/fullchain.pem
```

W `.env` ustaw `PUBLIC_URL=https://localhost:8443`, `HTTP_PORT=8081`, `HTTPS_PORT=8443`.

## Uruchomienie frontendu (Flutter)

### Wymagania

- Zainstalowany [Flutter SDK](https://docs.flutter.dev/install) (wersja stable, z Dartem 3.14 lub nowszym – tego wymaga `pubspec.yaml`).
- Przeglądarka internetowa.

Poprawność instalacji Fluttera można sprawdzić za pomocą poleceń:

```bash
flutter --version
flutter doctor
```

### Uruchomienie aplikacji

Z głównego katalogu repozytorium należy wykonać:

```bash
cd client
flutter pub get
flutter run -d web-server --web-port=3000
```

Aplikacja będzie dostępna pod adresem:

http://localhost:3000

Alternatywnie można uruchomić aplikację bezpośrednio w przeglądarce Google Chrome:

```bash
flutter run -d chrome --web-port=3000
```

### Przydatne polecenia

| Polecenie | Opis |
|-----------|------|
| `flutter pub get` | Pobranie zależności projektu |
| `flutter analyze` | Statyczna analiza kodu |
| `flutter test` | Uruchomienie testów |
| `flutter build web` | Zbudowanie wersji webowej |
| `flutter devices` | Wyświetlenie dostępnych urządzeń |

Do korzystania z funkcjonalności wymagających komunikacji z API konieczne jest również uruchomienie backendu Spring Boot na porcie 8080.

### Logowanie przez Keycloak

Przy uruchamianiu przez `flutter run` aplikacja domyślnie działa w trybie demonstracyjnym (formularz i konta z [KONTA.md](client/KONTA.md), bez serwera). W Docker Compose logowanie przez Keycloak jest już włączone. Aby włączyć je także w lokalnym Flutterze, wykonaj poniższe polecenia.

```bash
docker compose up -d keycloak backend   # z katalogu głównego repo
cd client
flutter run -d chrome --web-port=3000 --dart-define=AUTH_MODE=keycloak
```

Keycloak dopuszcza powrót na `http://localhost:3000` oraz na adres ustawiony przez `WEB_PORT` w Compose. Przyciski „Zaloguj się” i „Zarejestruj się” otwierają stronę Keycloaka w nowej karcie. Po zalogowaniu karta wraca na `redirect.html` i sama się zamyka. Sesja przetrwa odświeżenie strony, a „Wyloguj” kończy ją też w Keycloaku.

| `--dart-define` | Domyślnie | Opis |
|---|---|---|
| `AUTH_MODE` | `demo` | Lokalne demo albo `keycloak` z REST API dla gościa oraz zarządzania pokojami i rezerwacjami |
| `API_BASE_URL` | `http://localhost:8080/api/` | Adres API wraz z `/api/`. Obraz Docker używa ścieżki `/api/` względem adresu strony. |
| `KEYCLOAK_ISSUER` | `http://localhost:8180/realms/hotel` | Adres realmu; może być ścieżką względną (wersja za nginx) |
| `KEYCLOAK_CLIENT_ID` | `hotel-frontend` | Klient w Keycloaku |

**Telefon (Android) z lokalnym Keycloakiem:** przekieruj porty Keycloaka i API na komputer (`adb reverse tcp:8180 tcp:8180` oraz `adb reverse tcp:8080 tcp:8080`), i uruchom aplikację z `--dart-define=AUTH_MODE=keycloak`. Po zalogowaniu przeglądarka wraca do aplikacji przez `pl.tim.hotel:/oauth2redirect`. Z wdrożonym serwerem podaj `--dart-define=KEYCLOAK_ISSUER=https://<domena>/auth/realms/hotel` i `--dart-define=API_BASE_URL=https://<domena>/api/`.

Plik `client/web/redirect.html` pochodzi z pakietu `oidc` (`example/web/redirect.html`). Przy aktualizacji pakietu skopiuj go ponownie.
