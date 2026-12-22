package pl.tim.hotel.websocket;

import org.junit.jupiter.api.Test;
import pl.tim.hotel.event.ReservationChanged;
import pl.tim.hotel.event.RoomChanged;
import pl.tim.hotel.model.Reservation;
import pl.tim.hotel.model.ReservationStatus;
import pl.tim.hotel.model.RoomType;
import pl.tim.hotel.websocket.RealtimeMessage.AvailabilityChanged;
import pl.tim.hotel.websocket.RealtimeMessage.ReservationChangedMessage;
import pl.tim.hotel.websocket.RealtimeMessage.RoomChangedMessage;

import java.math.BigDecimal;
import java.time.Instant;

import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoMoreInteractions;
import static pl.tim.hotel.support.Fixtures.ANNA;
import static pl.tim.hotel.support.Fixtures.day;

class RealtimeNotifierTest {

    private static final Reservation BOOKED = new Reservation("HP-1", 201, RoomType.DOUBLE, ANNA.id(), ANNA.email(),
            ANNA.name(), day(2), day(5), BigDecimal.valueOf(870), ReservationStatus.ACTIVE, Instant.EPOCH);

    private final RealtimeSessions sessions = mock(RealtimeSessions.class);
    private final RealtimeNotifier notifier = new RealtimeNotifier(sessions);

    @Test
    void newReservationTakesItsTerm() {
        notifier.on(new ReservationChanged(null, BOOKED));

        verifyOwnerNotified();
        verify(sessions).sendToAll(new AvailabilityChanged(201, day(2), day(5)));
        verifyNoMoreInteractions(sessions);
    }

    @Test
    void movedReservationFreesTheOldTermAndTakesTheNewOne() {
        notifier.on(new ReservationChanged(BOOKED, BOOKED.withDates(day(10), day(12))));

        verifyOwnerNotified();
        verify(sessions).sendToAll(new AvailabilityChanged(201, day(2), day(5)));
        verify(sessions).sendToAll(new AvailabilityChanged(201, day(10), day(12)));
        verifyNoMoreInteractions(sessions);
    }

    @Test
    void cancelledReservationFreesItsTerm() {
        notifier.on(new ReservationChanged(BOOKED, BOOKED.withStatus(ReservationStatus.CANCELLED)));

        verifyOwnerNotified();
        verify(sessions).sendToAll(new AvailabilityChanged(201, day(2), day(5)));
        verifyNoMoreInteractions(sessions);
    }

    @Test
    void checkInDoesNotChangeAvailability() {
        notifier.on(new ReservationChanged(BOOKED, BOOKED.withStatus(ReservationStatus.CHECKED_IN)));

        verifyOwnerNotified();
        verifyNoMoreInteractions(sessions);
    }

    @Test
    void roomChangeGoesToEveryone() {
        notifier.on(new RoomChanged(201, RoomChanged.Change.UPDATED));

        verify(sessions).sendToAll(new RoomChangedMessage(201, RoomChanged.Change.UPDATED));
        verifyNoMoreInteractions(sessions);
    }

    private void verifyOwnerNotified() {
        verify(sessions).sendToOwnerAndAdmins(ANNA.id(), new ReservationChangedMessage("HP-1"));
    }
}
