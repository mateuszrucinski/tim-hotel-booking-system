package pl.tim.hotel.repository;

import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import pl.tim.hotel.entity.RoomEntity;

import java.util.List;
import java.util.Optional;

interface SpringDataRoomRepository extends JpaRepository<RoomEntity, Integer> {

    List<RoomEntity> findAllByOrderByNumberAsc();

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from RoomEntity r where r.number = :number")
    Optional<RoomEntity> findByNumberForUpdate(@Param("number") int number);
}

