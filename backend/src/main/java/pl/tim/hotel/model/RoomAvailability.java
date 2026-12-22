package pl.tim.hotel.model;

import java.time.LocalDate;
import java.util.List;

/**
 * Zajętość jednego pokoju w oknie dat [from, to) – dla kalendarza w aplikacji.
 *
 * @param occupied pobyty blokujące pokój, które nachodzą na okno (bez danych gości)
 */
public record RoomAvailability(Room room, LocalDate from, LocalDate to, List<OccupiedStay> occupied) {

    /** Zajęte noce: od {@code checkIn} włącznie do {@code checkOut} wyłącznie. */
    public record OccupiedStay(LocalDate checkIn, LocalDate checkOut) {
    }

    /** Noce w oknie, na które nie można zarezerwować pokoju, rosnąco i bez powtórzeń. */
    public List<LocalDate> occupiedNights() {
        return occupied.stream()
                .flatMap(stay -> stay.checkIn().datesUntil(stay.checkOut()))
                .filter(night -> !night.isBefore(from) && night.isBefore(to))
                .distinct()
                .sorted()
                .toList();
    }
}
