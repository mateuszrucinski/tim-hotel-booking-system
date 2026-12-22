package pl.tim.hotel.model;

import java.math.BigDecimal;

/**
 * Pokój hotelowy. Numer jest jego identyfikatorem (np. 101, 202).
 *
 * @param pricePerNight cena za noc w PLN
 */
public record Room(int number, RoomType type, BigDecimal pricePerNight, String description) {
}
