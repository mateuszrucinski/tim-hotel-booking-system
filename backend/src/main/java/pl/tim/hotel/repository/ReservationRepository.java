package pl.tim.hotel.repository;

import pl.tim.hotel.model.Reservation;

import java.util.List;
import java.util.Optional;

/**
 * Dostęp do zapisanych rezerwacji. Dziś działa {@link InMemoryReservationRepository};
 * wersję na PostgreSQL można dopisać jako drugą implementację (patrz {@code RoomRepository}).
 */
public interface ReservationRepository {

    /** Wszystkie rezerwacje, od najwcześniejszego przyjazdu. */
    List<Reservation> findAll();

    /** Rezerwacje jednego gościa ({@code sub} z tokena), od najwcześniejszego przyjazdu. */
    List<Reservation> findByGuestId(String guestId);

    List<Reservation> findByRoomNumber(int roomNumber);

    Optional<Reservation> findByCode(String code);

    /**
     * Pobiera rezerwację z blokadą zapisu na czas transakcji, żeby równoczesne zmiany tej samej
     * rezerwacji (np. nowy termin i anulowanie) nie nadpisały się nawzajem.
     */
    default Optional<Reservation> findByCodeForUpdate(String code) {
        return findByCode(code);
    }

    /** Dodaje nową rezerwację albo nadpisuje istniejącą o tym samym kodzie. */
    Reservation save(Reservation reservation);

    /** Kolejny wolny kod rezerwacji, np. {@code HP-1006}. */
    String nextCode();
}
