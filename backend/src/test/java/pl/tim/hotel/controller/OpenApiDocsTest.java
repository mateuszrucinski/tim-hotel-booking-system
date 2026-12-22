package pl.tim.hotel.controller;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Opis API i Swagger UI działają bez logowania i wskazują logowanie przez Keycloak. */
@SpringBootTest
@AutoConfigureMockMvc
class OpenApiDocsTest {

    private static final String OIDC = "http://localhost:8180/realms/hotel/protocol/openid-connect";

    @Autowired
    private MockMvc mockMvc;

    @Test
    void apiDocsDescribeEndpointsAndKeycloakLogin() throws Exception {
        mockMvc.perform(get("/v3/api-docs"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.info.title").value("Hotel Panorama API"))
                .andExpect(jsonPath("$.paths['/api/rooms'].get").exists())
                .andExpect(jsonPath("$.paths['/api/reservations'].post").exists())
                .andExpect(jsonPath("$.paths['/api/rooms/{number}/availability'].get").exists())
                .andExpect(jsonPath("$.paths['/api/reservations/{code}/check-in'].post").exists())
                .andExpect(jsonPath("$.paths['/api/reservations/{code}/dates'].put").exists())
                .andExpect(jsonPath("$.paths['/api/admin/rooms/{number}'].delete").exists())
                .andExpect(jsonPath("$.components.securitySchemes.keycloak.type").value("oauth2"))
                .andExpect(jsonPath("$.components.securitySchemes.keycloak.flows.authorizationCode.authorizationUrl")
                        .value(OIDC + "/auth"))
                .andExpect(jsonPath("$.components.securitySchemes.keycloak.flows.authorizationCode.tokenUrl")
                        .value(OIDC + "/token"))
                .andExpect(jsonPath("$.security[0].keycloak").exists());
    }

    @Test
    void swaggerUiIsServed() throws Exception {
        mockMvc.perform(get("/swagger-ui/index.html"))
                .andExpect(status().isOk());
        mockMvc.perform(get("/v3/api-docs/swagger-config"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.oauth2RedirectUrl").exists());
    }
}
