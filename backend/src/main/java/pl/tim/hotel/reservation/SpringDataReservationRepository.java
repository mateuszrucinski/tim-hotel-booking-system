package pl.tim.hotel.reservation;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;

interface SpringDataReservationRepository extends JpaRepository<ReservationEntity, String> {

    List<ReservationEntity> findAllByOrderByCheckInAscCodeAsc();

    List<ReservationEntity> findByGuestIdOrderByCheckInAscCodeAsc(String guestId);

    List<ReservationEntity> findByRoomNumberOrderByCheckInAscCodeAsc(int roomNumber);

    @Query(value = "SELECT nextval('reservation_code_seq')", nativeQuery = true)
    long nextCodeNumber();
}

