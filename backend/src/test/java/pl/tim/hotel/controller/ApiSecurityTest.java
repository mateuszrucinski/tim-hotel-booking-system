package pl.tim.hotel.controller;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import pl.tim.hotel.dto.UserResponse;
import pl.tim.hotel.service.KeycloakDirectory;
import pl.tim.hotel.support.ApiTest;
import pl.tim.hotel.support.TestTokens;

import java.util.List;

import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static pl.tim.hotel.support.TestTokens.ADMIN;
import static pl.tim.hotel.support.TestTokens.ANNA;
import static pl.tim.hotel.support.TestTokens.NO_ROLES;
import static pl.tim.hotel.support.TestTokens.as;

/**
 * Sprawdza cały łańcuch: nagłówek Bearer → JwtDecoder → KeycloakRoleConverter → reguły dostępu
 * → odpowiedź błędu. Podmieniamy tylko JwtDecoder (żeby nie potrzebować działającego Keycloaka).
 */
@ApiTest
class ApiSecurityTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @MockitoBean
    private KeycloakDirectory directory;

    @BeforeEach
    void setUpTokens() {
        TestTokens.register(jwtDecoder);
    }

    @Test
    void withoutTokenReturns401ProblemWithBearerChallenge() throws Exception {
        mockMvc.perform(get("/api/rooms"))
                .andExpect(status().isUnauthorized())
                .andExpect(header().string("WWW-Authenticate", containsString("Bearer")))
                .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHENTICATED"))
                .andExpect(jsonPath("$.instance").value("/api/rooms"));
    }

    @Test
    void invalidTokenReturns401WithInvalidTokenError() throws Exception {
        mockMvc.perform(as("forged", get("/api/me")))
                .andExpect(status().isUnauthorized())
                .andExpect(header().string("WWW-Authenticate", containsString("invalid_token")))
                .andExpect(jsonPath("$.code").value("UNAUTHENTICATED"));
    }

    @Test
    void meReturnsGuestIdentityAndMappedRole() throws Exception {
        mockMvc.perform(as(ANNA, get("/api/me")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value("anna-id"))
                .andExpect(jsonPath("$.username").value("anna@example.com"))
                .andExpect(jsonPath("$.email").value("anna@example.com"))
                .andExpect(jsonPath("$.name").value("Anna Kowalska"))
                .andExpect(jsonPath("$.roles").value(contains("ROLE_GUEST")));
    }

    @Test
    void accountWithoutHotelRoleCanAskWhoItIsButNothingElse() throws Exception {
        mockMvc.perform(as(NO_ROLES, get("/api/me")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.roles").isEmpty());
        mockMvc.perform(as(NO_ROLES, get("/api/rooms")))
                .andExpect(status().isForbidden())
                .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
                .andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test
    void adminEndpointsForbiddenForGuest() throws Exception {
        mockMvc.perform(as(ANNA, get("/api/admin/reservations")))
                .andExpect(status().isForbidden())
                .andExpect(header().string("WWW-Authenticate", containsString("insufficient_scope")))
                .andExpect(jsonPath("$.title").value("Brak uprawnień"))
                .andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test
    void adminEndpointsAllowedForAdmin() throws Exception {
        mockMvc.perform(as(ADMIN, get("/api/admin/reservations")))
                .andExpect(status().isOk());
    }

    @Test
    void directoryRequiresAdministratorBeforeContactingKeycloak() throws Exception {
        mockMvc.perform(get("/api/admin/users")).andExpect(status().isUnauthorized());
        mockMvc.perform(as(ANNA, get("/api/admin/users"))).andExpect(status().isForbidden());
        verifyNoInteractions(directory);
    }

    @Test
    void adminCanListAccountsWithoutBookings() throws Exception {
        when(directory.users()).thenReturn(List.of(
                new UserResponse("id-1", "Ola Kot", "ola@example.com", "GUEST", true)));
        mockMvc.perform(as(ADMIN, get("/api/admin/users")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].id").value("id-1"))
                .andExpect(jsonPath("$[0].name").value("Ola Kot"))
                .andExpect(jsonPath("$[0].role").value("GUEST"))
                .andExpect(jsonPath("$[0].enabled").value(true));
    }

    @Test
    void unknownApiPathReturns404Problem() throws Exception {
        mockMvc.perform(as(ANNA, get("/api/nie-ma-takiego")))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("ENDPOINT_NOT_FOUND"));
    }

    @Test
    void pathsOutsideApiAreDenied() throws Exception {
        mockMvc.perform(as(ADMIN, get("/cokolwiek")))
                .andExpect(status().isForbidden());
    }

    @Test
    void corsPreflightFromFlutterWebIsAllowed() throws Exception {
        mockMvc.perform(options("/api/reservations")
                        .header("Origin", "http://localhost:3000")
                        .header("Access-Control-Request-Method", "POST")
                        .header("Access-Control-Request-Headers", "Authorization, Content-Type"))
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
}
