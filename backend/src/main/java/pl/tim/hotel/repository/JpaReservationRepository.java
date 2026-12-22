package pl.tim.hotel.repository;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Repository;
import pl.tim.hotel.entity.ReservationEntity;
import pl.tim.hotel.model.Reservation;

import java.util.List;
import java.util.Optional;

/** Rezerwacje zapisywane w PostgreSQL przez Spring Data JPA. */
@Repository
@ConditionalOnProperty(name = "app.storage", havingValue = "postgres")
public class JpaReservationRepository implements ReservationRepository {

    private final SpringDataReservationRepository jpa;

    public JpaReservationRepository(SpringDataReservationRepository jpa) {
        this.jpa = jpa;
    }

    @Override
    public List<Reservation> findAll() {
        return jpa.findAllByOrderByCheckInAscCodeAsc().stream()
                .map(ReservationEntity::toDomain)
                .toList();
    }

    @Override
    public List<Reservation> findByGuestId(String guestId) {
        return jpa.findByGuestIdOrderByCheckInAscCodeAsc(guestId).stream()
                .map(ReservationEntity::toDomain)
                .toList();
    }

    @Override
    public List<Reservation> findByRoomNumber(int roomNumber) {
        return jpa.findByRoomNumberOrderByCheckInAscCodeAsc(roomNumber).stream()
                .map(ReservationEntity::toDomain)
                .toList();
    }

    @Override
    public Optional<Reservation> findByCode(String code) {
        return jpa.findById(code).map(ReservationEntity::toDomain);
    }

    @Override
    public Optional<Reservation> findByCodeForUpdate(String code) {
        return jpa.findByCodeForUpdate(code).map(ReservationEntity::toDomain);
    }

    @Override
    public Reservation save(Reservation reservation) {
        return jpa.save(ReservationEntity.from(reservation)).toDomain();
    }

    @Override
    public String nextCode() {
        return "HP-" + jpa.nextCodeNumber();
    }
}

