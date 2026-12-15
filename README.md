# TIM – Hotel Booking System

## Opis projektu

Aplikacja umożliwia klientom hotelu założenie konta i przeglądanie dostępnych pokoi z filtrowaniem po typie pokoju i przedziale cenowym. Klient może zarezerwować wybrany pokój na określony termin, sprawdzić swoje rezerwacje, zrobić zameldowanie i wymeldowanie (check-in/check-out) oraz anulować rezerwację. System pilnuje stanu pokoi (dostępny, zarezerwowany, zajęty), żeby nie dało się zarezerwować tego samego pokoju dwa razy w tym samym terminie. Administrator może dodawać, edytować i usuwać pokoje oraz zarządzać użytkownikami i rezerwacjami.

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
3. **Pełne REST API dla aplikacji mobilnej.** Dziś logika jest wołana bezpośrednio z widoków Vaadina. Potrzebujemy endpointów m.in. do: filtrowania pokoi, rezerwacji, „moich rezerwacji”, check-in/out, anulowania, CRUD pokoi i zarządzania użytkownikami / rezerwacjami (admin). Do tego DTO zamiast zwracania encji i globalny `@ControllerAdvice` do obsługi błędów (np. `RoomNotFoundException` → 404).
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

## Uruchomienie frontendu (Flutter)

### Wymagania

- Zainstalowany [Flutter SDK](https://docs.flutter.dev/install) (wersja stable).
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
