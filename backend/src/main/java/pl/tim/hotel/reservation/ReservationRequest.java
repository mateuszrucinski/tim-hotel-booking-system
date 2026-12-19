package pl.tim.hotel.reservation;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;

import java.time.LocalDate;

@Schema(name = "CreateReservationRequest", description = "Nowa rezerwacja zalogowanego gościa")
public record ReservationRequest(
        @NotNull(message = "Wybierz pokój.")
        @Min(value = 1, message = "Numer pokoju musi być dodatni.")
        @Schema(example = "201") Integer roomNumber,
        @NotNull(message = "Podaj datę przyjazdu.") @Schema(example = "2027-01-10") LocalDate checkIn,
        @NotNull(message = "Podaj datę wyjazdu.") @Schema(example = "2027-01-12") LocalDate checkOut) {
}
