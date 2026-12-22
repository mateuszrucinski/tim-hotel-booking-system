package pl.tim.hotel.websocket;

import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import pl.tim.hotel.event.ReservationChanged;
import pl.tim.hotel.event.RoomChanged;
import pl.tim.hotel.model.Reservation;
import pl.tim.hotel.websocket.RealtimeMessage.AvailabilityChanged;
import pl.tim.hotel.websocket.RealtimeMessage.ReservationChangedMessage;
import pl.tim.hotel.websocket.RealtimeMessage.RoomChangedMessage;

/**
 * Zamienia zdarzenia z serwisów na wiadomości WebSocket i wybiera odbiorców.
 *
 * <p>Działa dopiero <b>po zatwierdzeniu transakcji</b>: kto dostanie powiadomienie i od razu zapyta
 * przez HTTP, zobaczy już nowe dane, a wycofana zmiana nie wysyła nic.
 */
@Component
public class RealtimeNotifier {

    private final RealtimeSessions sessions;

    public RealtimeNotifier(RealtimeSessions sessions) {
        this.sessions = sessions;
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void on(ReservationChanged event) {
        Reservation before = event.before();
        Reservation after = event.after();
        sessions.sendToOwnerAndAdmins(after.guestId(), new ReservationChangedMessage(after.code()));

        boolean blockedBefore = before != null && before.status().blocksRoom();
        boolean blocksNow = after.status().blocksRoom();
        boolean sameStay = before != null
                && before.checkIn().equals(after.checkIn()) && before.checkOut().equals(after.checkOut());
        if (blockedBefore == blocksNow && sameStay) {
            return; // np. zameldowanie: pokój był i jest zajęty w tym samym terminie
        }
        if (blockedBefore) {
            sendAvailability(before);
        }
        if (blocksNow) {
            sendAvailability(after);
        }
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void on(RoomChanged event) {
        sessions.sendToAll(new RoomChangedMessage(event.roomNumber(), event.change()));
    }

    private void sendAvailability(Reservation stay) {
        sessions.sendToAll(new AvailabilityChanged(stay.roomNumber(), stay.checkIn(), stay.checkOut()));
    }
}
