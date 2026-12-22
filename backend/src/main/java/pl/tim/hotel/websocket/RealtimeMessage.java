package pl.tim.hotel.websocket;

import pl.tim.hotel.event.RoomChanged;

import java.time.Instant;
import java.time.LocalDate;

/**
 * Wiadomości wysyłane do aplikacji przez WebSocket. Mówią tylko, <b>co</b> się zmieniło – aktualne
 * dane aplikacja pobiera przez HTTP, gdzie działa zwykła kontrola uprawnień.
 */
public sealed interface RealtimeMessage {

    String type();

    /** Token przyjęty; od tej chwili przychodzą zdarzenia, aż do {@code expiresAt}. */
    record Authenticated(String type, Instant expiresAt) implements RealtimeMessage {
        Authenticated(Instant expiresAt) {
            this("authenticated", expiresAt);
        }
    }

    /**
     * Zmieniła się dostępność pokoju w terminie [from, to). Dostaje ją każdy zalogowany,
     * dlatego nie zawiera kodu rezerwacji ani danych gościa.
     */
    record AvailabilityChanged(String type, int roomNumber, LocalDate from, LocalDate to) implements RealtimeMessage {
        AvailabilityChanged(int roomNumber, LocalDate from, LocalDate to) {
            this("availabilityChanged", roomNumber, from, to);
        }
    }

    /** Zmieniła się rezerwacja. Tylko dla jej właściciela i administratorów. */
    record ReservationChangedMessage(String type, String code) implements RealtimeMessage {
        ReservationChangedMessage(String code) {
            this("reservationChanged", code);
        }
    }

    /** Dodano, zmieniono lub usunięto pokój. Dla każdego zalogowanego. */
    record RoomChangedMessage(String type, int roomNumber, RoomChanged.Change change) implements RealtimeMessage {
        RoomChangedMessage(int roomNumber, RoomChanged.Change change) {
            this("roomChanged", roomNumber, change);
        }
    }
}
