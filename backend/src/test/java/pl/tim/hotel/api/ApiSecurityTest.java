package pl.tim.hotel.api;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import pl.tim.hotel.config.SecurityConfig;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.BDDMockito.given;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Sprawdza cały łańcuch: nagłówek Bearer → JwtDecoder → KeycloakRoleConverter → reguły dostępu.
 * Podmieniamy tylko JwtDecoder (żeby nie potrzebować działającego Keycloaka), a resztę
 * konfiguracji bezpieczeństwa testujemy w wersji produkcyjnej.
 */
@WebMvcTest(controllers = {CurrentUserController.class, AdminController.class},
        properties = "app.cors.allowed-origins=http://localhost:3000")
@Import(SecurityConfig.class)
class ApiSecurityTest {

    private static final String GUEST_TOKEN = "guest-token";
    private static final String ADMIN_TOKEN = "admin-token";
    private static final String NO_ROLES_TOKEN = "no-roles-token";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @BeforeEach
    void setUpTokens() {
        Map<String, Jwt> tokens = Map.of(
                GUEST_TOKEN, keycloakToken(GUEST_TOKEN, "f3a1c2d4-guest", "anna@example.com",
                        List.of("default-roles-hotel", "offline_access", "uma_authorization", "GUEST")),
                ADMIN_TOKEN, keycloakToken(ADMIN_TOKEN, "9b7e5a10-admin", "admin@example.com",
                        List.of("ADMIN")),
                NO_ROLES_TOKEN, keycloakToken(NO_ROLES_TOKEN, "00000000-none", "nobody@example.com",
                        List.of("offline_access")));

        given(jwtDecoder.decode(anyString())).willAnswer(invocation -> {
            Jwt jwt = tokens.get(invocation.<String>getArgument(0));
            if (jwt == null) {
                throw new BadJwtException("invalid token");
            }
            return jwt;
        });
    }

    @Test
    void meWithoutTokenReturns401() throws Exception {
        mockMvc.perform(get("/api/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(header().exists("WWW-Authenticate"));
    }

    @Test
    void meWithInvalidTokenReturns401() throws Exception {
        mockMvc.perform(get("/api/me").header("Authorization", "Bearer forged"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void meReturnsGuestIdentityAndMappedRole() throws Exception {
        mockMvc.perform(get("/api/me").header("Authorization", "Bearer " + GUEST_TOKEN))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value("f3a1c2d4-guest"))
                .andExpect(jsonPath("$.username").value("anna@example.com"))
                .andExpect(jsonPath("$.email").value("anna@example.com"))
                .andExpect(jsonPath("$.roles").value(org.hamcrest.Matchers.contains("ROLE_GUEST")));
    }

    @Test
    void adminEndpointForbiddenForGuest() throws Exception {
        mockMvc.perform(get("/api/admin/ping").header("Authorization", "Bearer " + GUEST_TOKEN))
                .andExpect(status().isForbidden());
    }

    @Test
    void adminEndpointForbiddenWithoutHotelRole() throws Exception {
        mockMvc.perform(get("/api/admin/ping").header("Authorization", "Bearer " + NO_ROLES_TOKEN))
                .andExpect(status().isForbidden());
    }

    @Test
    void adminEndpointAllowedForAdmin() throws Exception {
        mockMvc.perform(get("/api/admin/ping").header("Authorization", "Bearer " + ADMIN_TOKEN))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ok"))
                .andExpect(jsonPath("$.adminId").value("9b7e5a10-admin"));
    }

    @Test
    void corsPreflightFromFlutterWebIsAllowed() throws Exception {
        mockMvc.perform(options("/api/me")
                        .header("Origin", "http://localhost:3000")
                        .header("Access-Control-Request-Method", "GET")
                        .header("Access-Control-Request-Headers", "Authorization"))
                .andExpect(status().isOk())
                .andExpect(header().string("Access-Control-Allow-Origin", "http://localhost:3000"));
    }

    @Test
    void corsPreflightFromUnknownOriginIsRejected() throws Exception {
        mockMvc.perform(options("/api/me")
                        .header("Origin", "http://evil.example")
                        .header("Access-Control-Request-Method", "GET"))
                .andExpect(status().isForbidden());
    }

    private static Jwt keycloakToken(String value, String sub, String username, List<String> realmRoles) {
        return Jwt.withTokenValue(value)
                .header("alg", "RS256")
                .issuer("http://localhost:8180/realms/hotel")
                .audience(List.of("hotel-api"))
                .subject(sub)
                .claim("preferred_username", username)
                .claim("email", username)
                .claim("realm_access", Map.of("roles", realmRoles))
                .issuedAt(Instant.now())
                .expiresAt(Instant.now().plusSeconds(300))
                .build();
    }
}
