package pl.tim.hotel.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import pl.tim.hotel.dto.ReservationResponse;
import pl.tim.hotel.model.ReservationStatus;
import pl.tim.hotel.service.ReservationService;

import java.util.List;

/**
 * Przegląd wszystkich rezerwacji. Pojedynczą rezerwację administrator anuluje, melduje
 * i wymeldowuje tymi samymi endpointami co gość ({@code /api/reservations/{code}/...}).
 */
@RestController
@RequestMapping("/api/admin/reservations")
@PreAuthorize("hasRole('ADMIN')")
@Tag(name = "Administrator – rezerwacje", description = "Wszystkie rezerwacje w hotelu (tylko ADMIN)")
public class AdminReservationController {

    private final ReservationService reservations;

    public AdminReservationController(ReservationService reservations) {
        this.reservations = reservations;
    }

    @GetMapping
    @Operation(summary = "Wszystkie rezerwacje", description = "Opcjonalnie tylko w danym stanie lub pokoju.")
    public List<ReservationResponse> all(@RequestParam(required = false) ReservationStatus status,
                                         @RequestParam(required = false) Integer roomNumber) {
        return reservations.all(status, roomNumber).stream().map(ReservationResponse::from).toList();
    }
}
