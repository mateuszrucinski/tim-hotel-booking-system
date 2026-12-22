package pl.tim.hotel.support;

import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import pl.tim.hotel.config.SecurityConfig;
import pl.tim.hotel.exception.SecurityProblemHandler;
import pl.tim.hotel.repository.InMemoryReservationRepository;
import pl.tim.hotel.repository.InMemoryRoomRepository;
import pl.tim.hotel.service.KeycloakDirectory;
import pl.tim.hotel.service.ReservationService;
import pl.tim.hotel.service.RoomService;

import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;
import java.time.Clock;

/**
 * Test warstwy HTTP: wszystkie kontrolery, obsługa błędów i produkcyjna konfiguracja
 * bezpieczeństwa, prawdziwe serwisy z danymi w pamięci i stały zegar ({@link Fixtures#TODAY}).
 * Keycloak nie jest potrzebny – tokeny rozpoznaje podmieniony dekoder ({@link TestTokens}).
 */
@Target(ElementType.TYPE)
@Retention(RetentionPolicy.RUNTIME)
@WebMvcTest(properties = {"app.cors.allowed-origins=http://localhost:3000", "app.storage=memory"})
@Import({KeycloakDirectory.class, SecurityConfig.class, SecurityProblemHandler.class, RoomService.class, ReservationService.class,
        InMemoryRoomRepository.class, InMemoryReservationRepository.class, ApiTest.FixedClock.class})
public @interface ApiTest {

    @TestConfiguration
    class FixedClock {
        @Bean
        Clock clock() {
            return Fixtures.CLOCK;
        }
    }
}
