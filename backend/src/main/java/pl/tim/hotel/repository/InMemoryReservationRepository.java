package pl.tim.hotel.repository;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Repository;
import pl.tim.hotel.model.Reservation;

import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Predicate;

/** Rezerwacje trzymane w pamięci – do czasu podłączenia bazy danych. */
@Repository
@ConditionalOnProperty(name = "app.storage", havingValue = "memory", matchIfMissing = true)
public class InMemoryReservationRepository implements ReservationRepository {

    private static final Comparator<Reservation> BY_CHECK_IN =
            Comparator.comparing(Reservation::checkIn).thenComparing(Reservation::code);

    private final Map<String, Reservation> reservations = new ConcurrentHashMap<>();
    private final AtomicInteger lastNumber = new AtomicInteger(1000);

    @Override
    public List<Reservation> findAll() {
        return find(r -> true);
    }

    @Override
    public List<Reservation> findByGuestId(String guestId) {
        return find(r -> r.guestId().equals(guestId));
    }

    @Override
    public List<Reservation> findByRoomNumber(int roomNumber) {
        return find(r -> r.roomNumber() == roomNumber);
    }

    @Override
    public Optional<Reservation> findByCode(String code) {
        return Optional.ofNullable(reservations.get(code));
    }

    @Override
    public Reservation save(Reservation reservation) {
        reservations.put(reservation.code(), reservation);
        return reservation;
    }

    @Override
    public String nextCode() {
        return "HP-" + lastNumber.incrementAndGet();
    }

    private List<Reservation> find(Predicate<Reservation> filter) {
        return reservations.values().stream().filter(filter).sorted(BY_CHECK_IN).toList();
    }

    /** Czyści wszystkie dane (używane w testach). */
    public void deleteAll() {
        reservations.clear();
        lastNumber.set(1000);
    }
}
