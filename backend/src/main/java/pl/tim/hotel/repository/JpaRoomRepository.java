package pl.tim.hotel.repository;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Repository;
import pl.tim.hotel.entity.RoomEntity;
import pl.tim.hotel.model.Room;

import java.util.List;
import java.util.Optional;

/** Pokoje zapisywane w PostgreSQL przez Spring Data JPA. */
@Repository
@ConditionalOnProperty(name = "app.storage", havingValue = "postgres")
public class JpaRoomRepository implements RoomRepository {

    private final SpringDataRoomRepository jpa;

    public JpaRoomRepository(SpringDataRoomRepository jpa) {
        this.jpa = jpa;
    }

    @Override
    public List<Room> findAll() {
        return jpa.findAllByOrderByNumberAsc().stream()
                .map(RoomEntity::toDomain)
                .toList();
    }

    @Override
    public Optional<Room> findByNumber(int number) {
        return jpa.findById(number).map(RoomEntity::toDomain);
    }

    @Override
    public Optional<Room> findByNumberForUpdate(int number) {
        return jpa.findByNumberForUpdate(number).map(RoomEntity::toDomain);
    }

    @Override
    public boolean existsByNumber(int number) {
        return jpa.existsById(number);
    }

    @Override
    public Room save(Room room) {
        return jpa.save(RoomEntity.from(room)).toDomain();
    }

    @Override
    public void deleteByNumber(int number) {
        jpa.deleteById(number);
    }
}

