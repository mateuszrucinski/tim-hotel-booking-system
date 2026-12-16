package pl.tim.hotel.security;

import org.junit.jupiter.api.Test;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;

import static org.assertj.core.api.Assertions.assertThat;

class KeycloakRoleConverterTest {

    private final KeycloakRoleConverter converter = new KeycloakRoleConverter();

    @Test
    void mapsGuestRoleAndIgnoresKeycloakDefaultRoles() {
        Jwt jwt = token(b -> b.claim("realm_access",
                Map.of("roles", List.of("default-roles-hotel", "offline_access", "uma_authorization", "GUEST"))));

        assertThat(authorities(jwt)).containsExactly("ROLE_GUEST");
    }

    @Test
    void mapsAdminRole() {
        Jwt jwt = token(b -> b.claim("realm_access", Map.of("roles", List.of("ADMIN"))));

        assertThat(authorities(jwt)).containsExactly("ROLE_ADMIN");
    }

    @Test
    void mapsBothRolesCaseInsensitivelyWithoutDuplicates() {
        Jwt jwt = token(b -> b.claim("realm_access", Map.of("roles", List.of("guest", "Admin", "GUEST"))));

        assertThat(authorities(jwt)).containsExactlyInAnyOrder("ROLE_GUEST", "ROLE_ADMIN");
    }

    @Test
    void returnsNoAuthoritiesWhenRealmAccessIsMissing() {
        Jwt jwt = token(b -> b.claim("scope", "openid profile"));

        assertThat(authorities(jwt)).isEmpty();
    }

    @Test
    void returnsNoAuthoritiesWhenRolesAreNotAList() {
        Jwt jwt = token(b -> b.claim("realm_access", Map.of("roles", "ADMIN")));

        assertThat(authorities(jwt)).isEmpty();
    }

    @Test
    void ignoresClientRolesFromResourceAccess() {
        // Role klienta (resource_access) nie nadają uprawnień – liczą się tylko role realmu.
        Jwt jwt = token(b -> b.claim("resource_access",
                Map.of("hotel-frontend", Map.of("roles", List.of("ADMIN")))));

        assertThat(authorities(jwt)).isEmpty();
    }

    private List<String> authorities(Jwt jwt) {
        Collection<GrantedAuthority> result = converter.convert(jwt);
        return result.stream().map(GrantedAuthority::getAuthority).toList();
    }

    private static Jwt token(Consumer<Jwt.Builder> claims) {
        Jwt.Builder builder = Jwt.withTokenValue("token")
                .header("alg", "RS256")
                .subject("user-id")
                .issuedAt(Instant.now())
                .expiresAt(Instant.now().plusSeconds(300));
        claims.accept(builder);
        return builder.build();
    }
}
