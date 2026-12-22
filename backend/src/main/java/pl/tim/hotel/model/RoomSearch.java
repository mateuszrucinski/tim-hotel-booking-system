package pl.tim.hotel.model;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * Filtry wyszukiwania pokoi. Każde pole jest opcjonalne; termin podaje się w całości
 * (przyjazd i wyjazd) albo wcale.
 */
public record RoomSearch(LocalDate checkIn, LocalDate checkOut, RoomType type,
                         BigDecimal minPrice, BigDecimal maxPrice) {

    public static RoomSearch all() {
        return new RoomSearch(null, null, null, null, null);
    }

    public boolean hasStay() {
        return checkIn != null && checkOut != null;
    }
}
