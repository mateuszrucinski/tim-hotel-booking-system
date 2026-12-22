package pl.tim.hotel.support;

import pl.tim.hotel.model.Room;
import pl.tim.hotel.model.RoomType;
import pl.tim.hotel.security.CurrentUser;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;

/** Wspólne dane testowe: stały „dzisiejszy” dzień, użytkownicy i pokoje. */
public final class Fixtures {

    public static final ZoneId ZONE = ZoneId.of("Europe/Warsaw");
    public static final LocalDate TODAY = LocalDate.of(2027, 1, 10);
    public static final Clock CLOCK = Clock.fixed(ZonedDateTime.of(TODAY.atTime(9, 0), ZONE).toInstant(), ZONE);

    public static final CurrentUser ANNA = new CurrentUser("anna-id", "anna@example.com", "Anna Kowalska", false);
    public static final CurrentUser JAN = new CurrentUser("jan-id", "jan@example.com", "Jan Nowak", false);
    public static final CurrentUser ADMIN = new CurrentUser("admin-id", "admin@example.com", "Admin Hotelu", true);

    public static final Room SINGLE_101 = room(101, RoomType.SINGLE, 180);
    public static final Room DOUBLE_201 = room(201, RoomType.DOUBLE, 290);
    public static final Room SUITE_301 = room(301, RoomType.SUITE, 480);

    private Fixtures() {
    }

    public static Room room(int number, RoomType type, int price) {
        return new Room(number, type, BigDecimal.valueOf(price), "Pokój " + number);
    }

    public static LocalDate day(int offsetFromToday) {
        return TODAY.plusDays(offsetFromToday);
    }
}
