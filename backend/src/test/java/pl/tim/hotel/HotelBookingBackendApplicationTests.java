package pl.tim.hotel;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import pl.tim.hotel.repository.ReservationRepository;
import pl.tim.hotel.repository.RoomRepository;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
class HotelBookingBackendApplicationTests {

    @Autowired
    private RoomRepository rooms;

    @Autowired
    private ReservationRepository reservations;

    @Test
    void contextLoadsWithDemoData() {
        assertThat(rooms.findAll()).hasSize(6);
        assertThat(reservations.findAll()).hasSize(5);
        assertThat(reservations.findByGuestId("a0000000-0000-4000-8000-000000000001"))
                .as("rezerwacje Anny – ID z realmu Keycloaka").hasSize(3);
    }
}
