package pl.tim.hotel.reservation;

import pl.tim.hotel.room.RoomType;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

/**
 * Rezerwacja pokoju przez gościa.
 *
 * <p>Gościa identyfikuje {@code guestId}, czyli claim {@code sub} z tokena Keycloaka – stały,
 * nawet gdy ktoś zmieni e-mail. E-mail i imię zapisujemy obok, żeby admin widział, czyja to
 * rezerwacja, bez pytania Keycloaka.
 *
 * <p>Typ pokoju i cenę zapamiętujemy z chwili rezerwacji: późniejsza zmiana cennika nie zmienia
 * kwoty już zarezerwowanego pobytu.
 *
 * @param checkIn  dzień przyjazdu
 * @param checkOut dzień wyjazdu (pokój jest wolny od tego dnia dla kolejnego gościa)
 */
public record Reservation(
        String code,
        int roomNumber,
        RoomType roomType,
        String guestId,
        String guestEmail,
        String guestName,
        LocalDate checkIn,
        LocalDate checkOut,
        BigDecimal totalPrice,
        ReservationStatus status,
        Instant createdAt) {

    public long nights() {
        return ChronoUnit.DAYS.between(checkIn, checkOut);
    }

    /** Czy pobyt nakłada się na termin [from, to). Wyjazd jednego dnia i przyjazd drugiego tego samego dnia się nie kłócą. */
    public boolean overlaps(LocalDate from, LocalDate to) {
        return checkIn.isBefore(to) && checkOut.isAfter(from);
    }

    public Reservation withStatus(ReservationStatus newStatus) {
        return new Reservation(code, roomNumber, roomType, guestId, guestEmail, guestName,
                checkIn, checkOut, totalPrice, newStatus, createdAt);
    }
}
