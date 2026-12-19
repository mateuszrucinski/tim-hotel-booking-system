package pl.tim.hotel.security;

import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

/**
 * Zalogowany użytkownik wyciągnięty z tokena – w formie wygodnej dla serwisów, które nie muszą
 * nic wiedzieć o JWT ani o Spring Security.
 *
 * @param id    claim {@code sub} – stałe ID użytkownika w Keycloaku
 * @param admin czy ma rolę {@code ROLE_ADMIN}
 */
public record CurrentUser(String id, String email, String name, boolean admin) {

    public static CurrentUser from(JwtAuthenticationToken authentication) {
        Jwt jwt = authentication.getToken();
        boolean admin = authentication.getAuthorities().stream()
                .map(GrantedAuthority::getAuthority)
                .anyMatch(HotelRole.ADMIN.authority()::equals);
        String email = jwt.getClaimAsString("email");
        String name = jwt.getClaimAsString("name");
        return new CurrentUser(jwt.getSubject(), email, name != null ? name : email, admin);
    }

    /** Czy może oglądać i zmieniać rezerwację należącą do gościa {@code ownerId}. */
    public boolean canAccess(String ownerId) {
        return admin || id.equals(ownerId);
    }
}
