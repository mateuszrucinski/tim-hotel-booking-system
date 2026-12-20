package pl.tim.hotel.config;

import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import pl.tim.hotel.reservation.Reservation;
import pl.tim.hotel.reservation.ReservationRepository;
import pl.tim.hotel.reservation.ReservationStatus;
import pl.tim.hotel.room.Room;
import pl.tim.hotel.room.RoomRepository;
import pl.tim.hotel.room.RoomType;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

/**
 * Przykładowe pokoje i rezerwacje – te same co w trybie demonstracyjnym aplikacji Flutter,
 * żeby po zalogowaniu było co oglądać. Włączone, dopóki dane są w pamięci
 * ({@code app.demo-data=false} wyłącza).
 *
 * <p>Rezerwacje należą do kont z {@code keycloak/import/hotel-realm.json}; ich ID (claim {@code sub})
 * są w realmie ustawione na stałe właśnie po to, żeby tu do nich pasowały.
 */
@Component
@ConditionalOnProperty(name = "app.demo-data", havingValue = "true", matchIfMissing = true)
public class DemoData implements ApplicationRunner {

    static final String ANNA_ID = "a0000000-0000-4000-8000-000000000001";
    static final String JAN_ID = "a0000000-0000-4000-8000-000000000002";

    private final RoomRepository rooms;
    private final ReservationRepository reservations;
    private final Clock clock;

    public DemoData(RoomRepository rooms, ReservationRepository reservations, Clock clock) {
        this.rooms = rooms;
        this.reservations = reservations;
        this.clock = clock;
    }

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        if (!rooms.findAll().isEmpty()) {
            return;
        }
        room(101, RoomType.SINGLE, 180, "Widok na ogród • biurko");
        room(102, RoomType.SINGLE, 210, "Balkon • widok na las");
        room(201, RoomType.DOUBLE, 290, "Podwójne łóżko • balkon");
        room(202, RoomType.DOUBLE, 320, "Dwa łóżka • widok na góry");
        room(301, RoomType.SUITE, 480, "Salon • taras z widokiem na góry");
        room(302, RoomType.SUITE, 550, "Dwie sypialnie • taras");

        LocalDate today = LocalDate.now(clock);
        String anna = "anna@example.com";
        String jan = "jan@example.com";
        reservation(ANNA_ID, anna, "Anna Kowalska", 301, today.minusDays(10), today.minusDays(7), ReservationStatus.CHECKED_OUT);
        reservation(ANNA_ID, anna, "Anna Kowalska", 102, today, today.plusDays(2), ReservationStatus.CHECKED_IN);
        reservation(JAN_ID, jan, "Jan Nowak", 302, today, today.plusDays(4), ReservationStatus.ACTIVE);
        reservation(ANNA_ID, anna, "Anna Kowalska", 202, today.plusDays(2), today.plusDays(5), ReservationStatus.ACTIVE);
        reservation(JAN_ID, jan, "Jan Nowak", 201, today.plusDays(6), today.plusDays(9), ReservationStatus.ACTIVE);
    }

    private void room(int number, RoomType type, int price, String description) {
        rooms.save(new Room(number, type, BigDecimal.valueOf(price), description));
    }

    private void reservation(String guestId, String email, String name, int roomNumber,
                             LocalDate checkIn, LocalDate checkOut, ReservationStatus status) {
        Room room = rooms.findByNumber(roomNumber).orElseThrow();
        BigDecimal total = room.pricePerNight().multiply(BigDecimal.valueOf(ChronoUnit.DAYS.between(checkIn, checkOut)));
        reservations.save(new Reservation(reservations.nextCode(), roomNumber, room.type(), guestId, email, name,
                checkIn, checkOut, total, status, Instant.now(clock)));
    }
}
