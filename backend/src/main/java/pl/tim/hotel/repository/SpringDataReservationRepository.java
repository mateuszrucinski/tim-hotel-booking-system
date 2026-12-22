package pl.tim.hotel.repository;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import pl.tim.hotel.entity.ReservationEntity;

import java.util.List;
import java.util.Optional;

interface SpringDataReservationRepository extends JpaRepository<ReservationEntity, String> {

    List<ReservationEntity> findAllByOrderByCheckInAscCodeAsc();

    List<ReservationEntity> findByGuestIdOrderByCheckInAscCodeAsc(String guestId);

    List<ReservationEntity> findByRoomNumberOrderByCheckInAscCodeAsc(int roomNumber);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from ReservationEntity r where r.code = :code")
    Optional<ReservationEntity> findByCodeForUpdate(@Param("code") String code);

    @Query(value = "SELECT nextval('reservation_code_seq')", nativeQuery = true)
    long nextCodeNumber();
}

