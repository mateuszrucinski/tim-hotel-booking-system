package pl.tim.hotel.service;

import org.assertj.core.api.ThrowableAssert.ThrowingCallable;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import pl.tim.hotel.event.ReservationChanged;
import pl.tim.hotel.exception.ApiException;
import pl.tim.hotel.model.Reservation;
import pl.tim.hotel.model.ReservationStatus;
import pl.tim.hotel.repository.InMemoryReservationRepository;
import pl.tim.hotel.repository.InMemoryRoomRepository;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static pl.tim.hotel.support.Fixtures.ADMIN;
import static pl.tim.hotel.support.Fixtures.ANNA;
import static pl.tim.hotel.support.Fixtures.CLOCK;
import static pl.tim.hotel.support.Fixtures.DOUBLE_201;
import static pl.tim.hotel.support.Fixtures.JAN;
import static pl.tim.hotel.support.Fixtures.SINGLE_101;
import static pl.tim.hotel.support.Fixtures.day;

class ReservationServiceTest {

    private InMemoryRoomRepository rooms;
    private InMemoryReservationRepository repository;
    private ReservationService service;
    private final List<Object> events = new ArrayList<>();

    @BeforeEach
    void setUp() {
        rooms = new InMemoryRoomRepository();
        repository = new InMemoryReservationRepository();
        rooms.save(SINGLE_101);
        rooms.save(DOUBLE_201);
        service = new ReservationService(repository, rooms, CLOCK, events::add);
    }

    @Test
    void createStoresGuestStayAndTotalPrice() {
        Reservation reservation = service.create(ANNA, 201, day(2), day(5));

        assertThat(reservation.code()).isEqualTo("HP-1001");
        assertThat(reservation.status()).isEqualTo(ReservationStatus.ACTIVE);
        assertThat(reservation.nights()).isEqualTo(3);
        assertThat(reservation.totalPrice()).isEqualByComparingTo("870");
        assertThat(reservation.roomType()).isEqualTo(DOUBLE_201.type());
        assertThat(reservation.guestId()).isEqualTo(ANNA.id());
        assertThat(reservation.guestEmail()).isEqualTo("anna@example.com");
        assertThat(repository.findByCode("HP-1001")).contains(reservation);
    }

    @Test
    void priceIsFixedAtBookingTime() {
        Reservation reservation = service.create(ANNA, 201, day(2), day(4));
        rooms.save(new pl.tim.hotel.model.Room(201, DOUBLE_201.type(), BigDecimal.valueOf(999), "droższy"));

        assertThat(service.get(reservation.code(), ANNA).totalPrice()).isEqualByComparingTo("580");
    }

    @Test
    void createValidatesTermAndRoom() {
        assertCode(() -> service.create(ANNA, 201, day(-1), day(2)), HttpStatus.BAD_REQUEST, "STAY_IN_PAST");
        assertCode(() -> service.create(ANNA, 201, day(3), day(3)), HttpStatus.BAD_REQUEST, "STAY_INVALID");
        assertCode(() -> service.create(ANNA, 201, day(1), day(32)), HttpStatus.BAD_REQUEST, "STAY_TOO_LONG");
        assertCode(() -> service.create(ANNA, 999, day(1), day(2)), HttpStatus.NOT_FOUND, "ROOM_NOT_FOUND");
    }

    @Test
    void reservationForTodayIsAllowed() {
        assertThat(service.create(ANNA, 101, day(0), day(1)).status()).isEqualTo(ReservationStatus.ACTIVE);
    }

    @Test
    void sameRoomCannotBeBookedTwiceInOverlappingTerm() {
        service.create(ANNA, 201, day(2), day(5));

        assertCode(() -> service.create(JAN, 201, day(4), day(6)), HttpStatus.CONFLICT, "ROOM_UNAVAILABLE");
        assertCode(() -> service.create(JAN, 201, day(1), day(9)), HttpStatus.CONFLICT, "ROOM_UNAVAILABLE");
        assertThat(service.create(JAN, 201, day(5), day(6)).code()).isEqualTo("HP-1002");
        assertThat(service.create(JAN, 101, day(3), day(4)).code()).isEqualTo("HP-1003");
    }

    @Test
    void guestSeesOnlyOwnReservationsAndAdminSeesAll() {
        Reservation annas = service.create(ANNA, 201, day(2), day(5));
        service.create(JAN, 101, day(1), day(2));

        assertThat(service.mine(ANNA)).containsExactly(annas);
        assertThat(service.get(annas.code(), ADMIN)).isEqualTo(annas);
        assertCode(() -> service.get(annas.code(), JAN), HttpStatus.NOT_FOUND, "RESERVATION_NOT_FOUND");
        assertThat(service.all(null, null)).hasSize(2);
        assertThat(service.all(null, 101)).extracting(Reservation::guestId).containsExactly(JAN.id());
    }

    @Test
    void cancelOnlyByOwnerOrAdminAndOnlyOnce() {
        String code = service.create(ANNA, 201, day(2), day(5)).code();

        assertCode(() -> service.cancel(code, JAN), HttpStatus.NOT_FOUND, "RESERVATION_NOT_FOUND");
        assertThat(service.cancel(code, ANNA).status()).isEqualTo(ReservationStatus.CANCELLED);
        assertCode(() -> service.cancel(code, ANNA), HttpStatus.CONFLICT, "RESERVATION_NOT_CANCELLABLE");

        String other = service.create(JAN, 101, day(1), day(2)).code();
        assertThat(service.cancel(other, ADMIN).status()).isEqualTo(ReservationStatus.CANCELLED);
    }

    @Test
    void checkInAndCheckOutFollowTheStay() {
        String code = service.create(ANNA, 201, day(0), day(3)).code();

        assertCode(() -> service.checkOut(code, ANNA), HttpStatus.CONFLICT, "RESERVATION_NOT_CHECKED_IN");
        assertThat(service.checkIn(code, ANNA).status()).isEqualTo(ReservationStatus.CHECKED_IN);
        assertCode(() -> service.checkIn(code, ANNA), HttpStatus.CONFLICT, "RESERVATION_NOT_ACTIVE");
        assertCode(() -> service.cancel(code, ANNA), HttpStatus.CONFLICT, "RESERVATION_NOT_CANCELLABLE");
        assertThat(service.checkOut(code, ANNA).status()).isEqualTo(ReservationStatus.CHECKED_OUT);
    }

    @Test
    void checkInIsNotPossibleBeforeArrivalDayOrOnDepartureDay() {
        String future = service.create(ANNA, 201, day(2), day(4)).code();
        assertCode(() -> service.checkIn(future, ANNA), HttpStatus.CONFLICT, "CHECK_IN_OUTSIDE_STAY");

        ReservationService onDepartureDay = new ReservationService(repository, rooms,
                Clock.offset(CLOCK, Duration.ofDays(4)), events::add);
        assertCode(() -> onDepartureDay.checkIn(future, ANNA), HttpStatus.CONFLICT, "CHECK_IN_OUTSIDE_STAY");

        ReservationService onArrivalDay = new ReservationService(repository, rooms,
                Clock.offset(CLOCK, Duration.ofDays(2)), events::add);
        assertThat(onArrivalDay.checkIn(future, ANNA).status()).isEqualTo(ReservationStatus.CHECKED_IN);
    }

    @Test
    void otherGuestCannotCheckInButAdminCan() {
        String code = service.create(ANNA, 201, day(0), day(2)).code();

        assertCode(() -> service.checkIn(code, JAN), HttpStatus.NOT_FOUND, "RESERVATION_NOT_FOUND");
        assertThat(service.checkIn(code, ADMIN).status()).isEqualTo(ReservationStatus.CHECKED_IN);
    }

    @Test
    void changeDatesMovesStayAndRecalculatesPriceAtBookedRate() {
        String code = service.create(ANNA, 201, day(2), day(5)).code();
        rooms.save(new pl.tim.hotel.model.Room(201, DOUBLE_201.type(), BigDecimal.valueOf(999), "droższy"));

        Reservation changed = service.changeDates(code, ANNA, day(10), day(12));

        assertThat(changed.checkIn()).isEqualTo(day(10));
        assertThat(changed.checkOut()).isEqualTo(day(12));
        assertThat(changed.totalPrice()).isEqualByComparingTo("580");
        assertThat(changed.status()).isEqualTo(ReservationStatus.ACTIVE);
        assertThat(repository.findByCode(code)).contains(changed);
        assertThat(service.create(JAN, 201, day(2), day(5)).code()).as("stary termin jest wolny").isNotNull();
    }

    @Test
    void ownCurrentTermDoesNotBlockTheChangeButOthersDo() {
        String code = service.create(ANNA, 201, day(2), day(5)).code();
        service.create(JAN, 201, day(7), day(9));

        assertThat(service.changeDates(code, ANNA, day(3), day(7)).nights()).isEqualTo(4);
        assertCode(() -> service.changeDates(code, ANNA, day(3), day(8)), HttpStatus.CONFLICT, "ROOM_UNAVAILABLE");
        assertThat(service.get(code, ANNA).checkOut()).as("nieudana zmiana niczego nie rusza").isEqualTo(day(7));
    }

    @Test
    void changeDatesFollowsTheSameDateRulesAsBooking() {
        String code = service.create(ANNA, 201, day(2), day(5)).code();

        assertCode(() -> service.changeDates(code, ANNA, day(-1), day(2)), HttpStatus.BAD_REQUEST, "STAY_IN_PAST");
        assertCode(() -> service.changeDates(code, ANNA, day(3), day(3)), HttpStatus.BAD_REQUEST, "STAY_INVALID");
        assertCode(() -> service.changeDates(code, ANNA, day(1), day(32)), HttpStatus.BAD_REQUEST, "STAY_TOO_LONG");
    }

    @Test
    void changeDatesOnlyByOwnerOrAdminAndBeforeCheckIn() {
        String code = service.create(ANNA, 201, day(0), day(2)).code();

        assertCode(() -> service.changeDates(code, JAN, day(1), day(3)), HttpStatus.NOT_FOUND, "RESERVATION_NOT_FOUND");
        assertThat(service.changeDates(code, ADMIN, day(0), day(3)).guestId()).isEqualTo(ANNA.id());
        service.checkIn(code, ANNA);
        assertCode(() -> service.changeDates(code, ANNA, day(1), day(3)),
                HttpStatus.CONFLICT, "RESERVATION_NOT_CHANGEABLE");

        String cancelled = service.create(ANNA, 101, day(1), day(2)).code();
        service.cancel(cancelled, ANNA);
        assertCode(() -> service.changeDates(cancelled, ANNA, day(3), day(4)),
                HttpStatus.CONFLICT, "RESERVATION_NOT_CHANGEABLE");
    }

    @Test
    void everySuccessfulChangeIsReportedAndFailedOnesAreNot() {
        Reservation created = service.create(ANNA, 201, day(0), day(3));
        Reservation moved = service.changeDates(created.code(), ANNA, day(0), day(2));
        Reservation checkedIn = service.checkIn(created.code(), ANNA);
        Reservation checkedOut = service.checkOut(created.code(), ANNA);
        assertThatThrownBy(() -> service.cancel(created.code(), ANNA)).isInstanceOf(ApiException.class);

        assertThat(events).containsExactly(
                new ReservationChanged(null, created),
                new ReservationChanged(created, moved),
                new ReservationChanged(moved, checkedIn),
                new ReservationChanged(checkedIn, checkedOut));
    }

    private static void assertCode(ThrowingCallable call, HttpStatus status, String code) {
        assertThatThrownBy(call).isInstanceOfSatisfying(ApiException.class, ex -> {
            assertThat(ex.status()).isEqualTo(status);
            assertThat(ex.code()).isEqualTo(code);
        });
    }
}
