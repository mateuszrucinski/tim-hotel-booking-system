package pl.tim.hotel.repository;

import pl.tim.hotel.model.Room;

import java.util.List;
import java.util.Optional;

/**
 * Dostęp do zapisanych pokoi. Serwisy znają tylko ten interfejs, więc nie zależą od sposobu
 * przechowywania danych.
 *
 * <p>Dziś działa {@link InMemoryRoomRepository}. Wersję na PostgreSQL (encja JPA + Flyway)
 * wystarczy dopisać jako drugą implementację tego interfejsu i włączyć ją ustawieniem
 * {@code app.storage}.
 */
public interface RoomRepository {

    /** Wszystkie pokoje posortowane rosnąco po numerze. */
    List<Room> findAll();

    Optional<Room> findByNumber(int number);

    /** Pobiera pokój z blokadą zapisu na czas transakcji rezerwacji. */
    default Optional<Room> findByNumberForUpdate(int number) {
        return findByNumber(number);
    }

    boolean existsByNumber(int number);

    /** Dodaje nowy pokój albo nadpisuje istniejący o tym samym numerze. */
    Room save(Room room);

    void deleteByNumber(int number);
}
