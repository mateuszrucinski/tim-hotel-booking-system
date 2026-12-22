package pl.tim.hotel.controller;

import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * Dane zalogowanego użytkownika odczytane z tokena. Przydaje się klientowi Flutter
 * (kim jestem, jakie mam role) i do sprawdzenia, czy integracja z Keycloakiem działa.
 */
@RestController
@RequestMapping("/api")
public class CurrentUserController {

    public record CurrentUserResponse(String id, String username, String email, String name, List<String> roles) {
    }

    @GetMapping("/me")
    public CurrentUserResponse currentUser(JwtAuthenticationToken authentication) {
        Jwt jwt = authentication.getToken();
        // Spring Security 7 dodaje też uprawnienia typu FACTOR_BEARER (czym się uwierzytelniono) – to nie są role.
        List<String> roles = authentication.getAuthorities().stream()
                .map(GrantedAuthority::getAuthority)
                .filter(authority -> authority.startsWith("ROLE_"))
                .sorted()
                .toList();
        return new CurrentUserResponse(
                jwt.getSubject(),
                jwt.getClaimAsString("preferred_username"),
                jwt.getClaimAsString("email"),
                jwt.getClaimAsString("name"),
                roles);
    }
}
