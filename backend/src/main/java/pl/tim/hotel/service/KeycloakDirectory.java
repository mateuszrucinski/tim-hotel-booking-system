package pl.tim.hotel.service;

import com.fasterxml.jackson.annotation.JsonProperty;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import pl.tim.hotel.dto.UserResponse;
import pl.tim.hotel.exception.ApiException;

import java.net.http.HttpClient;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;

/** Konto serwisowe hotel-directory ma tylko uprawnienie realm-management/view-users. */
@Service
public class KeycloakDirectory {

    private static final int PAGE_SIZE = 100;
    private static final String USERS = "/admin/realms/hotel/users";
    private final RestClient client;
    private final String secret;

    public KeycloakDirectory(@Value("${app.directory.base-url}") String baseUrl,
                             @Value("${app.directory.secret}") String secret) {
        var http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
        var factory = new JdkClientHttpRequestFactory(http);
        factory.setReadTimeout(Duration.ofSeconds(5));
        this.client = RestClient.builder().baseUrl(baseUrl).requestFactory(factory).build();
        this.secret = secret;
    }

    public List<UserResponse> users() {
        try {
            var form = new LinkedMultiValueMap<String, String>();
            form.add("grant_type", "client_credentials");
            form.add("client_id", "hotel-directory");
            form.add("client_secret", secret);
            form.add("scope", "kc-admin-api");
            Token token = client.post().uri("/realms/hotel/protocol/openid-connect/token")
                    .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                    .body(form).retrieve().body(Token.class);
            if (token == null || token.value() == null || token.value().isBlank()) throw unavailable();

            var users = new ArrayList<UserResponse>();
            for (int first = 0; ; first += PAGE_SIZE) {
                Profile[] page = client.get()
                        .uri(USERS + "?briefRepresentation=true&first={first}&max={max}", first, PAGE_SIZE)
                        .headers(headers -> headers.setBearerAuth(token.value()))
                        .retrieve().body(Profile[].class);
                if (page == null) throw unavailable();
                for (Profile profile : page) {
                    String role = hotelRole(token.value(), profile.id());
                    if (role != null) users.add(profile.toResponse(role));
                }
                if (page.length < PAGE_SIZE) return users;
            }
        } catch (RestClientException ex) {
            throw unavailable();
        }
    }

    // GUEST jest dziedziczona przez default-roles-hotel. ADMIN ma pierwszeństwo jak w aplikacji.
    private String hotelRole(String token, String id) {
        Role[] roles = client.get().uri(USERS + "/{id}/role-mappings/realm/composite", id)
                .headers(headers -> headers.setBearerAuth(token))
                .retrieve().body(Role[].class);
        if (roles == null) throw unavailable();
        boolean guest = false;
        for (Role role : roles) {
            if ("ADMIN".equals(role.name())) return "ADMIN";
            if ("GUEST".equals(role.name())) guest = true;
        }
        return guest ? "GUEST" : null;
    }

    private static ApiException unavailable() {
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "DIRECTORY_UNAVAILABLE",
                "Nie udało się pobrać kont użytkowników. Spróbuj ponownie.");
    }

    private record Token(@JsonProperty("access_token") String value) {}
    private record Role(String name) {}
    private record Profile(String id, String username, String email, String firstName, String lastName,
                           boolean enabled) {
        UserResponse toResponse(String role) {
            String name = (Objects.toString(firstName, "") + " " + Objects.toString(lastName, "")).trim();
            return new UserResponse(id, name.isEmpty() ? username : name, Objects.toString(email, ""), role, enabled);
        }
    }
}
