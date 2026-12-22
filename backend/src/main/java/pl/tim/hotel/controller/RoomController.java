package pl.tim.hotel.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import pl.tim.hotel.dto.RoomAvailabilityResponse;
import pl.tim.hotel.dto.RoomResponse;
import pl.tim.hotel.model.RoomSearch;
import pl.tim.hotel.model.RoomType;
import pl.tim.hotel.service.RoomService;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;

@RestController
@RequestMapping("/api/rooms")
@Tag(name = "Pokoje", description = "Przeglądanie i wyszukiwanie pokoi (gość i administrator)")
public class RoomController {

    private final RoomService rooms;

    public RoomController(RoomService rooms) {
        this.rooms = rooms;
    }

    @GetMapping
    @Operation(summary = "Lista pokoi z filtrami",
            description = "Bez terminu zwraca wszystkie pokoje. Z terminem (checkIn i checkOut razem) "
                    + "tylko pokoje wolne przez cały pobyt. Dzień wyjazdu jednego gościa może być dniem przyjazdu kolejnego.")
    public List<RoomResponse> search(
            @Parameter(description = "Dzień przyjazdu (RRRR-MM-DD)", example = "2027-01-10")
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate checkIn,
            @Parameter(description = "Dzień wyjazdu (RRRR-MM-DD)", example = "2027-01-12")
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate checkOut,
            @RequestParam(required = false) RoomType type,
            @Parameter(description = "Minimalna cena za noc") @RequestParam(required = false) BigDecimal minPrice,
            @Parameter(description = "Maksymalna cena za noc") @RequestParam(required = false) BigDecimal maxPrice) {
        return rooms.search(new RoomSearch(checkIn, checkOut, type, minPrice, maxPrice)).stream()
                .map(RoomResponse::from)
                .toList();
    }

    @GetMapping("/{number}")
    @Operation(summary = "Jeden pokój")
    public RoomResponse get(@PathVariable int number) {
        return RoomResponse.from(rooms.get(number));
    }

    @GetMapping("/{number}/availability")
    @Operation(summary = "Zajęte terminy pokoju (kalendarz)",
            description = "Zwraca pobyty blokujące pokój w oknie [from, to) i listę zajętych nocy, "
                    + "żeby kalendarz mógł od razu wyszarzyć dni. Noc to dzień przyjazdu, więc dzień, w którym "
                    + "ktoś wyjeżdża, nie jest zajęty. Bez danych gości. Okno najwyżej 366 dni; "
                    + "inaczej 400 RANGE_INVALID / RANGE_TOO_LONG, nieznany pokój 404 ROOM_NOT_FOUND.")
    public RoomAvailabilityResponse availability(
            @PathVariable int number,
            @Parameter(description = "Pierwszy dzień okna (włącznie)", example = "2027-03-01")
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @Parameter(description = "Dzień po ostatnim dniu okna (wyłącznie), np. 1 kwietnia dla całego marca",
                    example = "2027-04-01")
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        return RoomAvailabilityResponse.from(rooms.availability(number, from, to));
    }
}
