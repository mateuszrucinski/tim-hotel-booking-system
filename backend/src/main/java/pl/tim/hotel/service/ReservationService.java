package pl.tim.hotel.service;

import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import pl.tim.hotel.event.ReservationChanged;
import pl.tim.hotel.exception.ApiException;
import pl.tim.hotel.model.Reservation;
import pl.tim.hotel.model.ReservationStatus;
import pl.tim.hotel.model.Room;
import pl.tim.hotel.repository.ReservationRepository;
import pl.tim.hotel.repository.RoomRepository;
import pl.tim.hotel.security.CurrentUser;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * Reguły rezerwacji: wolny termin, kto może co zobaczyć i zmienić, dozwolone zmiany stanu.
 *
 * <p>Metody zmieniające dane są {@code synchronized}, żeby dwie osoby nie zarezerwowały naraz
 * tego samego pokoju. Przy bazie danych to zabezpieczenie powinna przejąć transakcja z blokadą
 * albo ograniczenie w bazie.
 */
@Service
public class ReservationService {

    private final ReservationRepository reservations;
    private final RoomRepository rooms;
    private final Clock clock;
    private final ApplicationEventPublisher events;

    public ReservationService(ReservationRepository reservations, RoomRepository rooms, Clock clock,
                              ApplicationEventPublisher events) {
        this.reservations = reservations;
        this.rooms = rooms;
        this.clock = clock;
        this.events = events;
    }

    /** Rezerwacje zalogowanego gościa. */
    @Transactional(readOnly = true)
    public List<Reservation> mine(CurrentUser user) {
        return reservations.findByGuestId(user.id());
    }

    /** Wszystkie rezerwacje – dla administratora, opcjonalnie tylko w danym stanie lub pokoju. */
    @Transactional(readOnly = true)
    public List<Reservation> all(ReservationStatus status, Integer roomNumber) {
        return reservations.findAll().stream()
                .filter(r -> status == null || r.status() == status)
                .filter(r -> roomNumber == null || r.roomNumber() == roomNumber)
                .toList();
    }

    /**
     * Rezerwacja o danym kodzie. Cudza rezerwacja wygląda dla gościa tak, jakby nie istniała
     * (404, nie 403), żeby nie dało się zgadywać kodów innych osób.
     */
    @Transactional(readOnly = true)
    public Reservation get(String code, CurrentUser user) {
        return reservations.findByCode(code)
                .filter(r -> user.canAccess(r.guestId()))
                .orElseThrow(() -> notFound(code));
    }

    @Transactional
    public synchronized Reservation create(CurrentUser user, int roomNumber, LocalDate checkIn, LocalDate checkOut) {
        StayRules.requireValidRange(checkIn, checkOut);
        requireNotInPast(checkIn);
        Room room = rooms.findByNumberForUpdate(roomNumber)
                .orElseThrow(() -> RoomService.notFound(roomNumber));
        requireFree(roomNumber, checkIn, checkOut, null);
        BigDecimal total = room.pricePerNight().multiply(BigDecimal.valueOf(ChronoUnit.DAYS.between(checkIn, checkOut)));
        return save(null, new Reservation(reservations.nextCode(), roomNumber, room.type(),
                user.id(), user.email(), user.name(), checkIn, checkOut, total,
                ReservationStatus.ACTIVE, Instant.now(clock)));
    }

    /**
     * Zmiana terminu przez właściciela lub administratora – tylko przed zameldowaniem, w tym samym
     * pokoju. Obowiązują te same zasady dat co przy nowej rezerwacji, a własny dotychczasowy termin
     * nie przeszkadza (pobyt można np. przesunąć o jeden dzień). Kwota zmienia się z liczbą nocy.
     */
    @Transactional
    public synchronized Reservation changeDates(String code, CurrentUser user, LocalDate checkIn, LocalDate checkOut) {
        Reservation reservation = getForUpdate(code, user);
        if (reservation.status() != ReservationStatus.ACTIVE) {
            throw ApiException.conflict("RESERVATION_NOT_CHANGEABLE",
                    "Termin można zmienić tylko przed zameldowaniem (obecny stan: " + reservation.status() + ").");
        }
        StayRules.requireValidRange(checkIn, checkOut);
        requireNotInPast(checkIn);
        // Ta sama blokada pokoju co przy tworzeniu: nikt nie zajmie nowego terminu w międzyczasie.
        rooms.findByNumberForUpdate(reservation.roomNumber())
                .orElseThrow(() -> RoomService.notFound(reservation.roomNumber()));
        requireFree(reservation.roomNumber(), checkIn, checkOut, code);
        return save(reservation, reservation.withDates(checkIn, checkOut));
    }

    /** Anulowanie przez właściciela lub administratora – tylko przed zameldowaniem. */
    @Transactional
    public synchronized Reservation cancel(String code, CurrentUser user) {
        Reservation reservation = getForUpdate(code, user);
        if (reservation.status() != ReservationStatus.ACTIVE) {
            throw ApiException.conflict("RESERVATION_NOT_CANCELLABLE",
                    "Można anulować tylko rezerwację przed zameldowaniem (obecny stan: " + reservation.status() + ").");
        }
        return save(reservation, reservation.withStatus(ReservationStatus.CANCELLED));
    }

    /** Zameldowanie przez gościa (lub administratora) – od dnia przyjazdu do dnia przed wyjazdem. */
    @Transactional
    public synchronized Reservation checkIn(String code, CurrentUser user) {
        Reservation reservation = getForUpdate(code, user);
        if (reservation.status() != ReservationStatus.ACTIVE) {
            throw ApiException.conflict("RESERVATION_NOT_ACTIVE",
                    "Zameldować można tylko aktywną rezerwację (obecny stan: " + reservation.status() + ").");
        }
        LocalDate today = today();
        if (today.isBefore(reservation.checkIn()) || !today.isBefore(reservation.checkOut())) {
            throw ApiException.conflict("CHECK_IN_OUTSIDE_STAY",
                    "Zameldowanie jest możliwe od " + reservation.checkIn() + " do dnia przed wyjazdem.");
        }
        return save(reservation, reservation.withStatus(ReservationStatus.CHECKED_IN));
    }

    /** Wymeldowanie przez gościa (lub administratora) – tylko po zameldowaniu; wcześniejszy wyjazd jest dozwolony. */
    @Transactional
    public synchronized Reservation checkOut(String code, CurrentUser user) {
        Reservation reservation = getForUpdate(code, user);
        if (reservation.status() != ReservationStatus.CHECKED_IN) {
            throw ApiException.conflict("RESERVATION_NOT_CHECKED_IN",
                    "Wymeldować można tylko zameldowanego gościa (obecny stan: " + reservation.status() + ").");
        }
        return save(reservation, reservation.withStatus(ReservationStatus.CHECKED_OUT));
    }

    /** Zapis i zgłoszenie zmiany; powiadomienia wychodzą dopiero po zatwierdzeniu transakcji. */
    private Reservation save(Reservation before, Reservation after) {
        Reservation saved = reservations.save(after);
        events.publishEvent(new ReservationChanged(before, saved));
        return saved;
    }

    private Reservation getForUpdate(String code, CurrentUser user) {
        return reservations.findByCodeForUpdate(code)
                .filter(r -> user.canAccess(r.guestId()))
                .orElseThrow(() -> notFound(code));
    }

    private void requireNotInPast(LocalDate checkIn) {
        if (checkIn.isBefore(today())) {
            throw ApiException.badRequest("STAY_IN_PAST", "Data przyjazdu nie może być w przeszłości.");
        }
    }

    /** @param ignoredCode rezerwacja, której termin właśnie zmieniamy, albo {@code null} */
    private void requireFree(int roomNumber, LocalDate checkIn, LocalDate checkOut, String ignoredCode) {
        boolean taken = reservations.findByRoomNumber(roomNumber).stream()
                .filter(r -> !r.code().equals(ignoredCode))
                .anyMatch(r -> r.status().blocksRoom() && r.overlaps(checkIn, checkOut));
        if (taken) {
            throw ApiException.conflict("ROOM_UNAVAILABLE",
                    "Pokój " + roomNumber + " jest już zajęty w wybranym terminie.");
        }
    }

    private LocalDate today() {
        return LocalDate.now(clock);
    }

    private static ApiException notFound(String code) {
        return ApiException.notFound("RESERVATION_NOT_FOUND", "Nie ma rezerwacji " + code + ".");
    }
}
