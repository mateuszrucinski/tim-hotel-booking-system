package pl.tim.hotel.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.security.OAuthFlow;
import io.swagger.v3.oas.models.security.OAuthFlows;
import io.swagger.v3.oas.models.security.Scopes;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Opis API w formacie OpenAPI ({@code /v3/api-docs}) i Swagger UI ({@code /swagger-ui.html}).
 *
 * <p>Przycisk „Authorize” w Swagger UI loguje przez Keycloak tak samo jak aplikacja
 * (Authorization Code + PKCE, klient {@code hotel-swagger}), a potem dołącza token do wywołań.
 */
@Configuration
public class OpenApiConfig {

    static final String KEYCLOAK_SCHEME = "keycloak";

    @Bean
    OpenAPI hotelOpenApi(@Value("${spring.security.oauth2.resourceserver.jwt.issuer-uri}") String issuer) {
        String oidc = issuer + "/protocol/openid-connect";
        return new OpenAPI()
                .info(new Info()
                        .title("Hotel Panorama API")
                        .version("v1")
                        .description("""
                                REST API systemu rezerwacji hotelowych.

                                **Logowanie:** kliknij *Authorize*, zostaw `client_id` bez zmian i zaloguj się kontem \
                                z Keycloaka (np. `anna@example.com` – gość, `admin@example.com` – administrator, hasło `demo123`).

                                **Błędy** mają zawsze format `application/problem+json`: `detail` to komunikat dla \
                                użytkownika, `code` – stały kod do obsługi w aplikacji (np. `ROOM_UNAVAILABLE`), \
                                `errors` – błędy poszczególnych pól przy walidacji.

                                **Daty** w formacie `RRRR-MM-DD`; `checkOut` to dzień wyjazdu (tego dnia pokój jest już wolny).

                                **Zmiany na żywo:** WebSocket `/api/ws`. Pierwsza wiadomość to \
                                `{"type": "authenticate", "token": "<access token>"}`, potem serwer wysyła `roomChanged`, \
                                `availabilityChanged` i `reservationChanged`. Szczegóły są w README."""))
                .components(new Components().addSecuritySchemes(KEYCLOAK_SCHEME, new SecurityScheme()
                        .type(SecurityScheme.Type.OAUTH2)
                        .description("Logowanie przez Keycloak (Authorization Code + PKCE)")
                        .flows(new OAuthFlows().authorizationCode(new OAuthFlow()
                                .authorizationUrl(oidc + "/auth")
                                .tokenUrl(oidc + "/token")
                                .scopes(new Scopes()
                                        .addString("openid", "Identyfikator użytkownika")
                                        .addString("profile", "Imię i nazwisko")
                                        .addString("email", "Adres e-mail"))))))
                .addSecurityItem(new SecurityRequirement().addList(KEYCLOAK_SCHEME));
    }
}
