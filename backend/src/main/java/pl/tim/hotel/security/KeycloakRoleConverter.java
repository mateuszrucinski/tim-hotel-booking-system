package pl.tim.hotel.security;

import org.springframework.core.convert.converter.Converter;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;

import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * Wyciąga role z tokena Keycloaka i zamienia je na uprawnienia Spring Security.
 *
 * <p>Keycloak zapisuje role realmu w claimie:
 * <pre>
 * "realm_access": { "roles": ["default-roles-hotel", "GUEST", "offline_access"] }
 * </pre>
 * Z tej listy bierzemy tylko role znane aplikacji ({@link HotelRole}) i zwracamy
 * {@code ROLE_GUEST} / {@code ROLE_ADMIN}. Pozostałe role Keycloaka są ignorowane.
 */
public class KeycloakRoleConverter implements Converter<Jwt, Collection<GrantedAuthority>> {

    static final String REALM_ACCESS_CLAIM = "realm_access";
    static final String ROLES_KEY = "roles";

    @Override
    public Collection<GrantedAuthority> convert(Jwt jwt) {
        return realmRoles(jwt).stream()
                .map(HotelRole::fromKeycloakRole)
                .flatMap(Optional::stream)
                .distinct()
                .map(role -> (GrantedAuthority) new SimpleGrantedAuthority(role.authority()))
                .toList();
    }

    private static List<String> realmRoles(Jwt jwt) {
        Map<String, Object> realmAccess = jwt.getClaimAsMap(REALM_ACCESS_CLAIM);
        if (realmAccess == null || !(realmAccess.get(ROLES_KEY) instanceof Collection<?> roles)) {
            return List.of();
        }
        return roles.stream()
                .filter(String.class::isInstance)
                .map(String.class::cast)
                .toList();
    }
}
