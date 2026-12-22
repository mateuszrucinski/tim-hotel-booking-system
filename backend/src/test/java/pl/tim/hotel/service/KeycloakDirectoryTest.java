package pl.tim.hotel.service;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import pl.tim.hotel.dto.UserResponse;
import pl.tim.hotel.exception.ApiException;

import java.net.InetSocketAddress;
import java.util.List;

import static java.nio.charset.StandardCharsets.UTF_8;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class KeycloakDirectoryTest {
    private HttpServer server;
    private KeycloakDirectory directory;

    @BeforeEach
    void start() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.start();
        directory = new KeycloakDirectory("http://127.0.0.1:" + server.getAddress().getPort(), "test");
    }

    @AfterEach
    void stop() {
        server.stop(0);
    }

    private void respond(String path, int status, String body) {
        server.createContext(path, exchange -> {
            try (exchange) {
                if (path.startsWith("/admin") &&
                        !"Bearer service".equals(exchange.getRequestHeaders().getFirst("Authorization"))) {
                    exchange.sendResponseHeaders(401, -1);
                    return;
                }
                byte[] bytes = body.getBytes(UTF_8);
                exchange.getResponseHeaders().set("Content-Type", "application/json");
                exchange.sendResponseHeaders(status, bytes.length);
                exchange.getResponseBody().write(bytes);
            }
        });
    }

    @Test
    void mapsEffectiveRolesAndSkipsAccountsWithoutHotelRole() {
        respond("/realms/hotel/protocol/openid-connect/token", 200, "{\"access_token\":\"service\"}");
        String users = "/admin/realms/hotel/users";
        respond(users, 200, """
                [{"id":"a","firstName":"Ewa","lastName":"Kot","email":"ewa@example.com","enabled":true},
                 {"id":"b","username":"ola","email":"ola@example.com","enabled":false},
                 {"id":"c","username":"internal","enabled":true}]
                """);
        respond(users + "/a/role-mappings/realm/composite", 200, "[{\"name\":\"GUEST\"}]");
        respond(users + "/b/role-mappings/realm/composite", 200, "[{\"name\":\"GUEST\"},{\"name\":\"ADMIN\"}]");
        respond(users + "/c/role-mappings/realm/composite", 200, "[]");
        assertEquals(List.of(
                new UserResponse("a", "Ewa Kot", "ewa@example.com", "GUEST", true),
                new UserResponse("b", "ola", "ola@example.com", "ADMIN", false)), directory.users());
    }

    @Test
    void serviceAuthenticationErrorDoesNotEndAdminSession() {
        respond("/realms/hotel/protocol/openid-connect/token", 401, "{}");
        var error = assertThrows(ApiException.class, directory::users);
        assertEquals(HttpStatus.SERVICE_UNAVAILABLE, error.status());
        assertEquals("DIRECTORY_UNAVAILABLE", error.code());
    }
}
