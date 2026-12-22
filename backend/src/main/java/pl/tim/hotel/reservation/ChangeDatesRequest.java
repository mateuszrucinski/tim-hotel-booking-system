package pl.tim.hotel.reservation;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotNull;

import java.time.LocalDate;

@Schema(name = "ChangeReservationDatesRequest", description = "Nowy termin istniejącej rezerwacji (obie daty)")
public record ChangeDatesRequest(
        @NotNull(message = "Podaj datę przyjazdu.") @Schema(example = "2027-01-11") LocalDate checkIn,
        @NotNull(message = "Podaj datę wyjazdu.") @Schema(example = "2027-01-14") LocalDate checkOut) {
}
