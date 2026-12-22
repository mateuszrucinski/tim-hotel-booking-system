package pl.tim.hotel.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import pl.tim.hotel.model.Room;
import pl.tim.hotel.model.RoomType;

import java.math.BigDecimal;

/** Dane pokoju wysyłane przez administratora przy dodawaniu i edycji. */
public final class RoomRequest {

    private RoomRequest() {
    }

    @Schema(name = "CreateRoomRequest", description = "Nowy pokój")
    public record Create(
            @NotNull(message = "Podaj numer pokoju.")
            @Min(value = 1, message = "Numer pokoju musi być dodatni.")
            @Max(value = 9999, message = "Numer pokoju może mieć najwyżej 4 cyfry.")
            @Schema(example = "401") Integer number,
            @NotNull(message = "Wybierz typ pokoju.") RoomType type,
            @NotNull(message = "Podaj cenę za noc.")
            @DecimalMin(value = "1", message = "Cena za noc musi wynosić co najmniej 1 zł.")
            @DecimalMax(value = "100000", message = "Cena za noc jest zbyt wysoka.")
            @Digits(integer = 6, fraction = 2, message = "Cena może mieć najwyżej 2 miejsca po przecinku.")
            @Schema(example = "350") BigDecimal pricePerNight,
            @NotBlank(message = "Podaj opis pokoju.")
            @Size(max = 200, message = "Opis może mieć najwyżej 200 znaków.")
            @Schema(example = "Widok na jezioro • balkon") String description) {

        public Room toRoom() {
            return new Room(number, type, pricePerNight, description.strip());
        }
    }

    @Schema(name = "UpdateRoomRequest", description = "Zmiana pokoju (numer jest w adresie i się nie zmienia)")
    public record Update(
            @NotNull(message = "Wybierz typ pokoju.") RoomType type,
            @NotNull(message = "Podaj cenę za noc.")
            @DecimalMin(value = "1", message = "Cena za noc musi wynosić co najmniej 1 zł.")
            @DecimalMax(value = "100000", message = "Cena za noc jest zbyt wysoka.")
            @Digits(integer = 6, fraction = 2, message = "Cena może mieć najwyżej 2 miejsca po przecinku.")
            @Schema(example = "350") BigDecimal pricePerNight,
            @NotBlank(message = "Podaj opis pokoju.")
            @Size(max = 200, message = "Opis może mieć najwyżej 200 znaków.")
            @Schema(example = "Widok na jezioro • balkon") String description) {
    }
}
