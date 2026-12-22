package pl.tim.hotel.repository;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Repository;
import pl.tim.hotel.model.Room;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentSkipListMap;

/**
 * Pokoje trzymane w pamięci – do czasu podłączenia bazy danych. Dane znikają po restarcie
 * (przy starcie wypełnia je {@code DemoData}).
 */
@Repository
@ConditionalOnProperty(name = "app.storage", havingValue = "memory", matchIfMissing = true)
public class InMemoryRoomRepository implements RoomRepository {

    private final Map<Integer, Room> rooms = new ConcurrentSkipListMap<>();

    @Override
    public List<Room> findAll() {
        return List.copyOf(rooms.values());
    }

    @Override
    public Optional<Room> findByNumber(int number) {
        return Optional.ofNullable(rooms.get(number));
    }

    @Override
    public boolean existsByNumber(int number) {
        return rooms.containsKey(number);
    }

    @Override
    public Room save(Room room) {
        rooms.put(room.number(), room);
        return room;
    }

    @Override
    public void deleteByNumber(int number) {
        rooms.remove(number);
    }

    /** Czyści wszystkie dane (używane w testach). */
    public void deleteAll() {
        rooms.clear();
    }
}
