package pl.tim.hotel.service;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import pl.tim.hotel.event.RoomChanged;
import pl.tim.hotel.exception.ApiException;
import pl.tim.hotel.model.Room;
import pl.tim.hotel.model.RoomAvailability;
import pl.tim.hotel.model.RoomSearch;
import pl.tim.hotel.model.RoomType;
import pl.tim.hotel.repository.InMemoryReservationRepository;
import pl.tim.hotel.repository.InMemoryRoomRepository;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static pl.tim.hotel.support.Fixtures.ANNA;
import static pl.tim.hotel.support.Fixtures.CLOCK;
import static pl.tim.hotel.support.Fixtures.DOUBLE_201;
import static pl.tim.hotel.support.Fixtures.SINGLE_101;
import static pl.tim.hotel.support.Fixtures.SUITE_301;
import static pl.tim.hotel.support.Fixtures.day;

class RoomServiceTest {

    private InMemoryRoomRepository roomRepository;
    private RoomService rooms;
    private ReservationService reservations;
    private final List<Object> events = new ArrayList<>();

    @BeforeEach
    void setUp() {
        roomRepository = new InMemoryRoomRepository();
        InMemoryReservationRepository reservationRepository = new InMemoryReservationRepository();
        rooms = new RoomService(roomRepository, reservationRepository, events::add);
        reservations = new ReservationService(reservationRepository, roomRepository, CLOCK, event -> { });
        roomRepository.save(SUITE_301);
        roomRepository.save(SINGLE_101);
        roomRepository.save(DOUBLE_201);
    }

    @Test
    void roomChangesAreReportedOnlyWhenTheySucceed() {
        rooms.create(new Room(401, RoomType.SINGLE, BigDecimal.TEN, "nowy"));
        rooms.update(401, RoomType.DOUBLE, BigDecimal.TEN, "zmieniony");
        rooms.delete(401);
        assertThatThrownBy(() -> rooms.delete(401)).isInstanceOf(ApiException.class);

        assertThat(events).containsExactly(
                new RoomChanged(401, RoomChanged.Change.CREATED),
                new RoomChanged(401, RoomChanged.Change.UPDATED),
                new RoomChanged(401, RoomChanged.Change.DELETED));
    }

    @Test
    void withoutFiltersReturnsAllRoomsSortedByNumber() {
        assertThat(rooms.search(RoomSearch.all())).extracting(Room::number).containsExactly(101, 201, 301);
    }

    @Test
    void filtersByTypeAndPriceRange() {
        assertThat(rooms.search(new RoomSearch(null, null, RoomType.DOUBLE, null, null)))
                .extracting(Room::number).containsExactly(201);
        assertThat(rooms.search(new RoomSearch(null, null, null, BigDecimal.valueOf(200), BigDecimal.valueOf(480))))
                .extracting(Room::number).containsExactly(201, 301);
    }

    @Test
    void stayHidesRoomsBookedInOverlappingTerm() {
        reservations.create(ANNA, 201, day(2), day(5));

        assertThat(rooms.search(new RoomSearch(day(4), day(6), null, null, null)))
                .extracting(Room::number).containsExactly(101, 301);
    }

    @Test
    void checkOutDayCanBeNextGuestsCheckInDay() {
        reservations.create(ANNA, 201, day(2), day(5));

        assertThat(rooms.search(new RoomSearch(day(5), day(7), null, null, null)))
                .extracting(Room::number).contains(201);
        assertThat(rooms.search(new RoomSearch(day(0), day(2), null, null, null)))
                .extracting(Room::number).contains(201);
    }

    @Test
    void cancelledReservationDoesNotBlockRoom() {
        String code = reservations.create(ANNA, 201, day(2), day(5)).code();
        reservations.cancel(code, ANNA);

        assertThat(rooms.search(new RoomSearch(day(3), day(4), null, null, null)))
                .extracting(Room::number).contains(201);
    }

    @Test
    void rejectsIncompleteOrInvalidFilters() {
        assertCode(() -> rooms.search(new RoomSearch(day(1), null, null, null, null)), "STAY_INCOMPLETE");
        assertCode(() -> rooms.search(new RoomSearch(day(3), day(3), null, null, null)), "STAY_INVALID");
        assertCode(() -> rooms.search(new RoomSearch(day(1), day(40), null, null, null)), "STAY_TOO_LONG");
        assertCode(() -> rooms.search(new RoomSearch(null, null, null, BigDecimal.TEN, BigDecimal.ONE)),
                "PRICE_RANGE_INVALID");
    }

    @Test
    void createRejectsDuplicateNumber() {
        assertCode(() -> rooms.create(new Room(101, RoomType.SUITE, BigDecimal.TEN, "x")), "ROOM_NUMBER_TAKEN");
    }

    @Test
    void updateKeepsNumberAndChangesDetails() {
        Room updated = rooms.update(101, RoomType.DOUBLE, BigDecimal.valueOf(250), "Nowy opis");

        assertThat(updated).isEqualTo(new Room(101, RoomType.DOUBLE, BigDecimal.valueOf(250), "Nowy opis"));
        assertThat(rooms.get(101)).isEqualTo(updated);
        assertCode(() -> rooms.update(999, RoomType.DOUBLE, BigDecimal.TEN, "x"), "ROOM_NOT_FOUND");
    }

    @Test
    void deleteIsBlockedByActiveReservationButNotByCancelledOne() {
        String code = reservations.create(ANNA, 201, day(2), day(5)).code();
        assertCode(() -> rooms.delete(201), "ROOM_HAS_RESERVATIONS");

        reservations.cancel(code, ANNA);
        rooms.delete(201);
        assertThat(roomRepository.existsByNumber(201)).isFalse();
    }

    @Test
    void availabilityListsBlockingStaysOverlappingTheWindow() {
        reservations.create(ANNA, 201, day(1), day(4));        // nachodzi na początek okna
        reservations.create(ANNA, 201, day(8), day(10));       // w środku okna
        String cancelled = reservations.create(ANNA, 201, day(5), day(7)).code();
        reservations.cancel(cancelled, ANNA);                  // anulowana – nie blokuje
        reservations.create(ANNA, 201, day(12), day(14));      // zaczyna się w dniu końca okna – poza nim
        reservations.create(ANNA, 101, day(3), day(5));        // inny pokój

        RoomAvailability availability = rooms.availability(201, day(2), day(12));

        assertThat(availability.occupied()).containsExactly(
                new RoomAvailability.OccupiedStay(day(1), day(4)),
                new RoomAvailability.OccupiedStay(day(8), day(10)));
        // Noce przycięte do okna; dzień wyjazdu (day 4, day 10) jest wolny.
        assertThat(availability.occupiedNights()).containsExactly(day(2), day(3), day(8), day(9));
    }

    @Test
    void availabilityOfFreeRoomIsEmpty() {
        RoomAvailability availability = rooms.availability(101, day(0), day(30));

        assertThat(availability.occupied()).isEmpty();
        assertThat(availability.occupiedNights()).isEmpty();
    }

    @Test
    void availabilityValidatesRoomAndWindow() {
        assertCode(() -> rooms.availability(999, day(0), day(5)), "ROOM_NOT_FOUND");
        assertCode(() -> rooms.availability(101, day(5), day(5)), "RANGE_INVALID");
        assertCode(() -> rooms.availability(101, day(0), day(367)), "RANGE_TOO_LONG");
        assertThat(rooms.availability(101, day(0), day(366)).occupied()).isEmpty();
    }

    private static void assertCode(org.assertj.core.api.ThrowableAssert.ThrowingCallable call, String code) {
        assertThatThrownBy(call).isInstanceOf(ApiException.class).extracting("code").isEqualTo(code);
    }
}
