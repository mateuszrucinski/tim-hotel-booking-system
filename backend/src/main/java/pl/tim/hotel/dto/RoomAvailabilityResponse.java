package pl.tim.hotel.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import pl.tim.hotel.model.RoomAvailability;

import java.time.LocalDate;
import java.util.List;

@Schema(name = "RoomAvailability", description = "Zajęte terminy pokoju – do zaznaczenia w kalendarzu")
public record RoomAvailabilityResponse(
        @Schema(example = "201") int roomNumber,
        @Schema(description = "Początek okna (włącznie)", example = "2027-03-01") LocalDate from,
        @Schema(description = "Koniec okna (wyłącznie)", example = "2027-04-01") LocalDate to,
        @Schema(description = "Pobyty blokujące pokój; noce od checkIn włącznie do checkOut wyłącznie")
        List<RoomAvailability.OccupiedStay> occupied,
        @Schema(description = "Noce w oknie, których nie można zarezerwować (gotowe do wyszarzenia w kalendarzu)",
                example = "[\"2027-03-05\", \"2027-03-06\", \"2027-03-07\"]")
        List<LocalDate> occupiedNights) {

    public static RoomAvailabilityResponse from(RoomAvailability availability) {
        return new RoomAvailabilityResponse(availability.room().number(), availability.from(), availability.to(),
                availability.occupied(), availability.occupiedNights());
    }
}
