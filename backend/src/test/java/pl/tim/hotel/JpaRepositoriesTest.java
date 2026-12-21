package pl.tim.hotel;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.transaction.annotation.Transactional;
import pl.tim.hotel.reservation.JpaReservationRepository;
import pl.tim.hotel.reservation.Reservation;
import pl.tim.hotel.reservation.ReservationRepository;
import pl.tim.hotel.reservation.ReservationStatus;
import pl.tim.hotel.room.JpaRoomRepository;
import pl.tim.hotel.room.Room;
import pl.tim.hotel.room.RoomRepository;
import pl.tim.hotel.room.RoomType;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@Transactional
class JpaRepositoriesTest {

    @Autowired
    private RoomRepository rooms;

    @Autowired
    private ReservationRepository reservations;

    @Test
    void usesPostgresRepositories() {
        assertThat(rooms).isInstanceOf(JpaRoomRepository.class);
        assertThat(reservations).isInstanceOf(JpaReservationRepository.class);
    }

    @Test
    void roomCrudAndSortingWork() {
        rooms.save(new Room(402, RoomType.SUITE, BigDecimal.valueOf(600), "Penthouse"));
        rooms.save(new Room(401, RoomType.SINGLE, BigDecimal.valueOf(190), "Cichy pokój"));

        assertThat(rooms.existsByNumber(401)).isTrue();
        assertThat(rooms.findByNumberForUpdate(401))
                .isPresent()
                .get()
                .extracting(Room::description)
                .isEqualTo("Cichy pokój");
        assertThat(rooms.findAll())
                .extracting(Room::number)
                .containsSubsequence(101, 201, 301, 401, 402);

        rooms.deleteByNumber(401);
        assertThat(rooms.existsByNumber(401)).isFalse();
    }

    @Test
    void reservationSequenceAndQueriesWork() {
        String code1 = reservations.nextCode();
        String code2 = reservations.nextCode();
        assertThat(code1).startsWith("HP-");
        assertThat(code2).isNotEqualTo(code1);

        Reservation r = new Reservation(
                code1, 101, RoomType.SINGLE, "guest-test-1", "test@example.com", "Test Guest",
                LocalDate.of(2027, 5, 10), LocalDate.of(2027, 5, 12),
                BigDecimal.valueOf(360), ReservationStatus.ACTIVE, Instant.parse("2027-01-01T10:00:00Z"));
        reservations.save(r);

        assertThat(reservations.findByCode(code1)).contains(r);
        assertThat(reservations.findByCodeForUpdate(code1)).contains(r);
        assertThat(reservations.findByGuestId("guest-test-1")).containsExactly(r);
        assertThat(reservations.findByRoomNumber(101)).contains(r);
    }
}

