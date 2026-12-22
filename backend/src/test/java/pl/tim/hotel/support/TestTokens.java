package pl.tim.hotel.support;

import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.BDDMockito.given;

/**
 * Tokeny w postaci, w jakiej wystawia je Keycloak (claimy {@code sub}, {@code email},
 * {@code realm_access.roles}). Podmieniony {@link JwtDecoder} zwraca je dla umownych wartości
 * nagłówka, a dla każdej innej rzuca wyjątek jak przy sfałszowanym tokenie.
 */
public final class TestTokens {

    public static final String ANNA = "anna-token";
    public static final String JAN = "jan-token";
    public static final String ADMIN = "admin-token";
    public static final String NO_ROLES = "no-roles-token";

    private static final Map<String, Jwt> TOKENS = Map.of(
            ANNA, token(ANNA, Fixtures.ANNA.id(), "anna@example.com", "Anna Kowalska",
                    List.of("default-roles-hotel", "offline_access", "uma_authorization", "GUEST")),
            JAN, token(JAN, Fixtures.JAN.id(), "jan@example.com", "Jan Nowak", List.of("GUEST")),
            ADMIN, token(ADMIN, Fixtures.ADMIN.id(), "admin@example.com", "Admin Hotelu", List.of("ADMIN")),
            NO_ROLES, token(NO_ROLES, "nobody-id", "nobody@example.com", "Bez Roli", List.of("offline_access")));

    private TestTokens() {
    }

    public static void register(JwtDecoder decoder) {
        given(decoder.decode(anyString())).willAnswer(invocation -> {
            Jwt jwt = TOKENS.get(invocation.<String>getArgument(0));
            if (jwt == null) {
                throw new BadJwtException("invalid token");
            }
            return jwt;
        });
    }

    /** Dodaje nagłówek {@code Authorization: Bearer <token>}. */
    public static MockHttpServletRequestBuilder as(String token, MockHttpServletRequestBuilder request) {
        return request.header("Authorization", "Bearer " + token);
    }

    /** Token tego samego użytkownika pod inną nazwą i z inną datą ważności. */
    public static Jwt copy(String token, String value, Instant expiresAt) {
        Jwt original = TOKENS.get(token);
        return Jwt.withTokenValue(value)
                .headers(headers -> headers.putAll(original.getHeaders()))
                .claims(claims -> claims.putAll(original.getClaims()))
                .expiresAt(expiresAt)
                .build();
    }

    private static Jwt token(String value, String sub, String email, String name, List<String> realmRoles) {
        return Jwt.withTokenValue(value)
                .header("alg", "RS256")
                .issuer("http://localhost:8180/realms/hotel")
                .audience(List.of("hotel-api"))
                .subject(sub)
                .claim("preferred_username", email)
                .claim("email", email)
                .claim("name", name)
                .claim("realm_access", Map.of("roles", realmRoles))
                .issuedAt(Instant.now())
                .expiresAt(Instant.now().plusSeconds(300))
                .build();
    }
}
