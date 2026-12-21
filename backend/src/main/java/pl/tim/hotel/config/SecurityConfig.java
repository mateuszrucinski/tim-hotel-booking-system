package pl.tim.hotel.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.jwt.JwtClaimNames;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import pl.tim.hotel.error.SecurityProblemHandler;
import pl.tim.hotel.realtime.WebSocketConfig;
import pl.tim.hotel.security.KeycloakRoleConverter;

import java.util.List;

/**
 * Backend jako OAuth2 Resource Server.
 *
 * <p>Nie ma tu logowania, haseł ani sesji. Każde żądanie do {@code /api/**} musi mieć nagłówek
 * {@code Authorization: Bearer <access token z Keycloaka>}. Spring sprawdza podpis tokena kluczem
 * publicznym Keycloaka (JWKS), wystawcę ({@code iss}), odbiorcę ({@code aud}) i datę ważności
 * – adresy są w {@code application.properties}. Role z tokena zamienia {@link KeycloakRoleConverter}.
 */
@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    @Bean
    SecurityFilterChain apiSecurity(HttpSecurity http, CorsConfigurationSource corsConfigurationSource,
                                    SecurityProblemHandler problemHandler) throws Exception {
        http
                .cors(cors -> cors.configurationSource(corsConfigurationSource))
                // Token w nagłówku zamiast ciasteczka sesji => CSRF nie dotyczy, sesja niepotrzebna.
                .csrf(csrf -> csrf.disable())
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                        .requestMatchers("/actuator/health", "/actuator/health/**").permitAll()
                        // Opis API i Swagger UI są publiczne; samo wywołanie endpointów wymaga tokena.
                        .requestMatchers("/v3/api-docs", "/v3/api-docs/**", "/swagger-ui.html", "/swagger-ui/**").permitAll()
                        // Przeglądarka nie doda nagłówka do WebSocketu: token sprawdza RealtimeHandler w pierwszej wiadomości.
                        .requestMatchers(HttpMethod.GET, WebSocketConfig.PATH).permitAll()
                        .requestMatchers("/api/admin/**").hasRole("ADMIN")
                        // /api/me działa dla każdego zalogowanego, żeby aplikacja mogła sprawdzić, kim jest użytkownik.
                        .requestMatchers("/api/me").authenticated()
                        // Reszta API tylko dla kont z rolą hotelową (konto bez roli dostaje 403).
                        .requestMatchers("/api/**").hasAnyRole("GUEST", "ADMIN")
                        .anyRequest().denyAll()
                )
                .oauth2ResourceServer(oauth2 -> oauth2
                        .jwt(jwt -> jwt.jwtAuthenticationConverter(jwtAuthenticationConverter()))
                        .authenticationEntryPoint(problemHandler)
                        .accessDeniedHandler(problemHandler))
                // 401/403 w formacie problem+json także dla żądań bez nagłówka Authorization.
                .exceptionHandling(errors -> errors
                        .authenticationEntryPoint(problemHandler)
                        .accessDeniedHandler(problemHandler));

        return http.build();
    }

    @Bean
    JwtAuthenticationConverter jwtAuthenticationConverter() {
        JwtAuthenticationConverter converter = new JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(new KeycloakRoleConverter());
        // Nazwa zalogowanego użytkownika = "sub" (stałe ID z Keycloaka). Po nim wiążemy rezerwacje z gościem.
        converter.setPrincipalClaimName(JwtClaimNames.SUB);
        return converter;
    }

    @Bean
    CorsConfigurationSource corsConfigurationSource(
            @Value("${app.cors.allowed-origins}") List<String> allowedOrigins) {
        CorsConfiguration config = new CorsConfiguration();
        config.setAllowedOrigins(allowedOrigins);
        config.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        config.setAllowedHeaders(List.of("Authorization", "Content-Type"));
        config.setExposedHeaders(List.of("WWW-Authenticate"));
        config.setMaxAge(3600L);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", config);
        return source;
    }
}
