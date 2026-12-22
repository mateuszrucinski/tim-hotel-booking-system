package pl.tim.hotel.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import pl.tim.hotel.model.Reservation;
import pl.tim.hotel.model.ReservationStatus;
import pl.tim.hotel.model.RoomType;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

@Schema(name = "Reservation", description = "Rezerwacja pokoju")
public record ReservationResponse(
        @Schema(example = "HP-1006") String code,
        @Schema(example = "201") int roomNumber,
        RoomType roomType,
        @Schema(example = "2027-01-10") LocalDate checkIn,
        @Schema(example = "2027-01-12") LocalDate checkOut,
        @Schema(example = "2") long nights,
        @Schema(description = "Kwota za cały pobyt w PLN", example = "580") BigDecimal totalPrice,
        ReservationStatus status,
        Guest guest,
        Instant createdAt) {

    @Schema(name = "ReservationGuest", description = "Gość, który złożył rezerwację")
    public record Guest(
            @Schema(description = "ID użytkownika w Keycloaku (claim sub)") String id,
            @Schema(example = "anna@example.com") String email,
            @Schema(example = "Anna Kowalska") String name) {
    }

    public static ReservationResponse from(Reservation r) {
        return new ReservationResponse(r.code(), r.roomNumber(), r.roomType(), r.checkIn(), r.checkOut(),
                r.nights(), r.totalPrice(), r.status(), new Guest(r.guestId(), r.guestEmail(), r.guestName()),
                r.createdAt());
    }
}
