package pl.tim.hotel.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import pl.tim.hotel.model.Room;
import pl.tim.hotel.model.RoomType;

import java.math.BigDecimal;

@Schema(name = "Room", description = "Pokój hotelowy")
public record RoomResponse(
        @Schema(example = "201") int number,
        RoomType type,
        @Schema(description = "Cena za noc w PLN", example = "290") BigDecimal pricePerNight,
        @Schema(example = "Podwójne łóżko • balkon") String description) {

    public static RoomResponse from(Room room) {
        return new RoomResponse(room.number(), room.type(), room.pricePerNight(), room.description());
    }
}
