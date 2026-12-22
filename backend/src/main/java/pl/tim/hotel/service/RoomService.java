package pl.tim.hotel.service;

import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import pl.tim.hotel.event.RoomChanged;
import pl.tim.hotel.exception.ApiException;
import pl.tim.hotel.model.Reservation;
import pl.tim.hotel.model.ReservationStatus;
import pl.tim.hotel.model.Room;
import pl.tim.hotel.model.RoomAvailability;
import pl.tim.hotel.model.RoomSearch;
import pl.tim.hotel.model.RoomType;
import pl.tim.hotel.repository.ReservationRepository;
import pl.tim.hotel.repository.RoomRepository;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Comparator;
import java.util.List;

/** Wyszukiwanie pokoi i zarządzanie nimi przez administratora. */
@Service
public class RoomService {

    private final RoomRepository rooms;
    private final ReservationRepository reservations;
    private final ApplicationEventPublisher events;

    public RoomService(RoomRepository rooms, ReservationRepository reservations,
                       ApplicationEventPublisher events) {
        this.rooms = rooms;
        this.reservations = reservations;
        this.events = events;
    }

    /**
     * Pokoje spełniające filtry. Gdy podano termin, zwraca tylko pokoje wolne przez cały pobyt.
     */
    @Transactional(readOnly = true)
    public List<Room> search(RoomSearch search) {
        if ((search.checkIn() == null) != (search.checkOut() == null)) {
            throw ApiException.badRequest("STAY_INCOMPLETE", "Podaj datę przyjazdu i datę wyjazdu.");
        }
        if (search.hasStay()) {
            StayRules.requireValidRange(search.checkIn(), search.checkOut());
        }
        if (search.minPrice() != null && search.maxPrice() != null
                && search.minPrice().compareTo(search.maxPrice()) > 0) {
            throw ApiException.badRequest("PRICE_RANGE_INVALID",
                    "Cena minimalna nie może być większa od maksymalnej.");
        }
        return rooms.findAll().stream()
                .filter(room -> search.type() == null || room.type() == search.type())
                .filter(room -> search.minPrice() == null || room.pricePerNight().compareTo(search.minPrice()) >= 0)
                .filter(room -> search.maxPrice() == null || room.pricePerNight().compareTo(search.maxPrice()) <= 0)
                .filter(room -> !search.hasStay() || isFree(room.number(), search))
                .toList();
    }

    @Transactional(readOnly = true)
    public Room get(int number) {
        return rooms.findByNumber(number).orElseThrow(() -> notFound(number));
    }

    /** Najdłuższe okno, o które można zapytać jednym razem. */
    public static final int MAX_AVAILABILITY_DAYS = 366;

    /**
     * Zajęte terminy pokoju w oknie [from, to) – aktywne i trwające pobyty, które nachodzą na okno.
     * Bez danych gości, więc może to oglądać każdy zalogowany.
     */
    @Transactional(readOnly = true)
    public RoomAvailability availability(int number, LocalDate from, LocalDate to) {
        Room room = get(number);
        if (!to.isAfter(from)) {
            throw ApiException.badRequest("RANGE_INVALID", "Data końcowa musi być późniejsza niż początkowa.");
        }
        if (ChronoUnit.DAYS.between(from, to) > MAX_AVAILABILITY_DAYS) {
            throw ApiException.badRequest("RANGE_TOO_LONG",
                    "Jednorazowo można sprawdzić najwyżej " + MAX_AVAILABILITY_DAYS + " dni.");
        }
        List<RoomAvailability.OccupiedStay> occupied = reservations.findByRoomNumber(number).stream()
                .filter(r -> r.status().blocksRoom() && r.overlaps(from, to))
                .sorted(Comparator.comparing(Reservation::checkIn))
                .map(r -> new RoomAvailability.OccupiedStay(r.checkIn(), r.checkOut()))
                .toList();
        return new RoomAvailability(room, from, to, occupied);
    }

    @Transactional
    public synchronized Room create(Room room) {
        if (rooms.existsByNumber(room.number())) {
            throw ApiException.conflict("ROOM_NUMBER_TAKEN", "Pokój o numerze " + room.number() + " już istnieje.");
        }
        return save(room, RoomChanged.Change.CREATED);
    }

    /** Zmienia typ, cenę i opis. Numer pokoju się nie zmienia. */
    @Transactional
    public synchronized Room update(int number, RoomType type, BigDecimal pricePerNight, String description) {
        get(number);
        return save(new Room(number, type, pricePerNight, description), RoomChanged.Change.UPDATED);
    }

    /** Usuwa pokój, o ile nie ma w nim aktywnych ani trwających pobytów. */
    @Transactional
    public synchronized void delete(int number) {
        get(number);
        boolean inUse = reservations.findByRoomNumber(number).stream()
                .map(Reservation::status)
                .anyMatch(ReservationStatus::blocksRoom);
        if (inUse) {
            throw ApiException.conflict("ROOM_HAS_RESERVATIONS",
                    "Pokoju " + number + " nie można usunąć, bo ma aktywne rezerwacje.");
        }
        rooms.deleteByNumber(number);
        events.publishEvent(new RoomChanged(number, RoomChanged.Change.DELETED));
    }

    private Room save(Room room, RoomChanged.Change change) {
        Room saved = rooms.save(room);
        events.publishEvent(new RoomChanged(saved.number(), change));
        return saved;
    }

    private boolean isFree(int roomNumber, RoomSearch search) {
        return reservations.findByRoomNumber(roomNumber).stream()
                .noneMatch(r -> r.status().blocksRoom() && r.overlaps(search.checkIn(), search.checkOut()));
    }

    public static ApiException notFound(int number) {
        return ApiException.notFound("ROOM_NOT_FOUND", "Nie ma pokoju o numerze " + number + ".");
    }
}
