package pl.tim.hotel.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.time.Clock;
import java.time.ZoneId;

/**
 * Zegar aplikacji. „Dzisiaj” liczymy w strefie czasowej hotelu, a nie serwera (kontener ma UTC).
 * W testach podstawiamy stały zegar, żeby reguły dat dawały zawsze ten sam wynik.
 */
@Configuration
public class TimeConfig {

    @Bean
    Clock clock(@Value("${app.time-zone:Europe/Warsaw}") ZoneId zone) {
        return Clock.system(zone);
    }
}
