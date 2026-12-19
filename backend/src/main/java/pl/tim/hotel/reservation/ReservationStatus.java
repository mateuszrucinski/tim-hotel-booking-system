package pl.tim.hotel.reservation;

/**
 * Stan rezerwacji. Dozwolone przejścia:
 * <pre>
 * ACTIVE ──zameldowanie──▶ CHECKED_IN ──wymeldowanie──▶ CHECKED_OUT
 *   │
 *   └──anulowanie──▶ CANCELLED
 * </pre>
 */
public enum ReservationStatus {
    /** Zarezerwowana, gość jeszcze się nie zameldował. */
    ACTIVE,
    /** Gość jest w hotelu. */
    CHECKED_IN,
    /** Pobyt zakończony. */
    CHECKED_OUT,
    /** Anulowana – nie blokuje już pokoju. */
    CANCELLED;

    /** Czy rezerwacja w tym stanie zajmuje pokój w swoim terminie. */
    public boolean blocksRoom() {
        return this == ACTIVE || this == CHECKED_IN;
    }
}
