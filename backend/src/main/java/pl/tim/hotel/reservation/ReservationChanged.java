package pl.tim.hotel.reservation;

/**
 * Zdarzenie wewnętrzne: rezerwacja powstała ({@code before == null}) albo się zmieniła.
 * Serwis zgłasza je w trakcie transakcji, a odbiorcy reagują dopiero po jej zatwierdzeniu.
 */
public record ReservationChanged(Reservation before, Reservation after) {
}
