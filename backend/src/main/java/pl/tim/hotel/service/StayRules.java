package pl.tim.hotel.service;

import pl.tim.hotel.exception.ApiException;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

/** Wspólne zasady dotyczące terminu pobytu – dla wyszukiwania i dla rezerwacji. */
public final class StayRules {

    /** Najdłuższy pobyt, jaki można zarezerwować jednym razem. */
    public static final int MAX_NIGHTS = 30;

    private StayRules() {
    }

    public static void requireValidRange(LocalDate checkIn, LocalDate checkOut) {
        if (!checkOut.isAfter(checkIn)) {
            throw ApiException.badRequest("STAY_INVALID", "Data wyjazdu musi być późniejsza niż data przyjazdu.");
        }
        if (ChronoUnit.DAYS.between(checkIn, checkOut) > MAX_NIGHTS) {
            throw ApiException.badRequest("STAY_TOO_LONG",
                    "Jednorazowo można zarezerwować najwyżej " + MAX_NIGHTS + " nocy.");
        }
    }
}
