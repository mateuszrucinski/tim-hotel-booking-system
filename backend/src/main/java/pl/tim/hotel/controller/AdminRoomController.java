package pl.tim.hotel.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;
import pl.tim.hotel.dto.RoomRequest;
import pl.tim.hotel.dto.RoomResponse;
import pl.tim.hotel.model.Room;
import pl.tim.hotel.service.RoomService;

import java.net.URI;

@RestController
@RequestMapping("/api/admin/rooms")
@PreAuthorize("hasRole('ADMIN')")
@Tag(name = "Administrator – pokoje", description = "Dodawanie, edycja i usuwanie pokoi (tylko ADMIN)")
public class AdminRoomController {

    private final RoomService rooms;

    public AdminRoomController(RoomService rooms) {
        this.rooms = rooms;
    }

    @PostMapping
    @Operation(summary = "Dodaj pokój", description = "409 ROOM_NUMBER_TAKEN, gdy numer jest zajęty.")
    public ResponseEntity<RoomResponse> create(@Valid @RequestBody RoomRequest.Create request) {
        Room room = rooms.create(request.toRoom());
        URI location = ServletUriComponentsBuilder.fromCurrentContextPath()
                .path("/api/rooms/{number}").buildAndExpand(room.number()).toUri();
        return ResponseEntity.created(location).body(RoomResponse.from(room));
    }

    @PutMapping("/{number}")
    @Operation(summary = "Zmień typ, cenę lub opis pokoju")
    public RoomResponse update(@PathVariable int number, @Valid @RequestBody RoomRequest.Update request) {
        return RoomResponse.from(rooms.update(number, request.type(), request.pricePerNight(),
                request.description().strip()));
    }

    @DeleteMapping("/{number}")
    @Operation(summary = "Usuń pokój", description = "409 ROOM_HAS_RESERVATIONS, gdy pokój ma aktywne lub trwające pobyty.")
    public ResponseEntity<Void> delete(@PathVariable int number) {
        rooms.delete(number);
        return ResponseEntity.noContent().build();
    }
}
