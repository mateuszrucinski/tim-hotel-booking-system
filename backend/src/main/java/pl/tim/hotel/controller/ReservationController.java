package pl.tim.hotel.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;
import pl.tim.hotel.dto.ChangeDatesRequest;
import pl.tim.hotel.dto.ReservationRequest;
import pl.tim.hotel.dto.ReservationResponse;
import pl.tim.hotel.model.Reservation;
import pl.tim.hotel.security.CurrentUser;
import pl.tim.hotel.service.ReservationService;

import java.net.URI;
import java.util.List;

@RestController
@RequestMapping("/api/reservations")
@Tag(name = "Moje rezerwacje", description = "Rezerwacje zalogowanego gościa: składanie, zmiana terminu, anulowanie, zameldowanie i wymeldowanie. "
        + "Administrator może wykonać te same operacje na każdej rezerwacji.")
public class ReservationController {

    private final ReservationService reservations;

    public ReservationController(ReservationService reservations) {
        this.reservations = reservations;
    }

    @GetMapping
    @Operation(summary = "Moje rezerwacje", description = "Wszystkie rezerwacje zalogowanego gościa, od najwcześniejszego przyjazdu.")
    public List<ReservationResponse> mine(JwtAuthenticationToken authentication) {
        return reservations.mine(CurrentUser.from(authentication)).stream()
                .map(ReservationResponse::from)
                .toList();
    }

    @PostMapping
    @Operation(summary = "Zarezerwuj pokój",
            description = "400 STAY_INVALID / STAY_IN_PAST / STAY_TOO_LONG, 404 ROOM_NOT_FOUND, "
                    + "409 ROOM_UNAVAILABLE, gdy ktoś inny zarezerwował już ten termin.")
    public ResponseEntity<ReservationResponse> create(@Valid @RequestBody ReservationRequest request,
                                                      JwtAuthenticationToken authentication) {
        Reservation reservation = reservations.create(CurrentUser.from(authentication),
                request.roomNumber(), request.checkIn(), request.checkOut());
        URI location = ServletUriComponentsBuilder.fromCurrentRequest()
                .path("/{code}").buildAndExpand(reservation.code()).toUri();
        return ResponseEntity.created(location).body(ReservationResponse.from(reservation));
    }

    @GetMapping("/{code}")
    @Operation(summary = "Jedna rezerwacja", description = "Gość widzi tylko swoje rezerwacje (cudze dają 404), administrator wszystkie.")
    public ReservationResponse get(@PathVariable String code, JwtAuthenticationToken authentication) {
        return ReservationResponse.from(reservations.get(code, CurrentUser.from(authentication)));
    }

    @PutMapping("/{code}/dates")
    @Operation(summary = "Zmień termin rezerwacji",
            description = "Tylko przed zameldowaniem i w tym samym pokoju. Kwota jest przeliczana po cenie za noc "
                    + "z chwili rezerwacji. 400 STAY_INVALID / STAY_IN_PAST / STAY_TOO_LONG, "
                    + "409 ROOM_UNAVAILABLE, gdy nowy termin jest zajęty, 409 RESERVATION_NOT_CHANGEABLE "
                    + "po zameldowaniu, wymeldowaniu lub anulowaniu.")
    public ReservationResponse changeDates(@PathVariable String code, @Valid @RequestBody ChangeDatesRequest request,
                                           JwtAuthenticationToken authentication) {
        return ReservationResponse.from(reservations.changeDates(code, CurrentUser.from(authentication),
                request.checkIn(), request.checkOut()));
    }

    @PostMapping("/{code}/cancel")
    @Operation(summary = "Anuluj rezerwację",
            description = "Tylko przed zameldowaniem; inaczej 409 RESERVATION_NOT_CANCELLABLE.")
    public ReservationResponse cancel(@PathVariable String code, JwtAuthenticationToken authentication) {
        return ReservationResponse.from(reservations.cancel(code, CurrentUser.from(authentication)));
    }

    @PostMapping("/{code}/check-in")
    @Operation(summary = "Zamelduj się",
            description = "ACTIVE → CHECKED_IN, od dnia przyjazdu do dnia przed wyjazdem; "
                    + "inaczej 409 RESERVATION_NOT_ACTIVE / CHECK_IN_OUTSIDE_STAY.")
    public ReservationResponse checkIn(@PathVariable String code, JwtAuthenticationToken authentication) {
        return ReservationResponse.from(reservations.checkIn(code, CurrentUser.from(authentication)));
    }

    @PostMapping("/{code}/check-out")
    @Operation(summary = "Wymelduj się",
            description = "CHECKED_IN → CHECKED_OUT (można wyjechać wcześniej); inaczej 409 RESERVATION_NOT_CHECKED_IN.")
    public ReservationResponse checkOut(@PathVariable String code, JwtAuthenticationToken authentication) {
        return ReservationResponse.from(reservations.checkOut(code, CurrentUser.from(authentication)));
    }
}
