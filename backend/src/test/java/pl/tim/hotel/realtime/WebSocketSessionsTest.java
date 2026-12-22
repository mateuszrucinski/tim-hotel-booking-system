package pl.tim.hotel.realtime;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.support.TransactionTemplate;
import pl.tim.hotel.reservation.ReservationService;
import pl.tim.hotel.support.Fixtures;
import pl.tim.hotel.support.TestTokens;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.WebSocket;
import java.net.http.WebSocketHandshakeException;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CompletionStage;
import java.util.concurrent.CompletionException;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.catchThrowableOfType;
import static org.mockito.BDDMockito.willReturn;
import static org.mockito.BDDMockito.willThrow;
import static pl.tim.hotel.support.TestTokens.ADMIN;
import static pl.tim.hotel.support.TestTokens.ANNA;
import static pl.tim.hotel.support.TestTokens.JAN;
import static pl.tim.hotel.support.TestTokens.NO_ROLES;

/**
 * Cały backend na prawdziwym porcie i kilka sesji połączonych prawdziwym WebSocketem.
 * Zmiany idą przez REST, tak jak z aplikacji. Podstawiony jest tylko dekoder tokenów.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "app.websocket.auth-timeout=2s",
        "app.cors.allowed-origins=http://localhost:3000",
        "spring.datasource.url=jdbc:h2:mem:websocket;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DEFAULT_NULL_ORDERING=HIGH;DB_CLOSE_DELAY=-1"})
class WebSocketSessionsTest {

    private static final LocalDate FROM = LocalDate.now().plusDays(60);

    @Value("${local.server.port}")
    private int port;
    @Autowired
    private JsonMapper json;
    @Autowired
    private ReservationService reservations;
    @Autowired
    private TransactionTemplate transactions;
    @MockitoBean
    private JwtDecoder jwtDecoder;

    private final HttpClient http = HttpClient.newHttpClient();
    private final List<Client> opened = new ArrayList<>();

    @BeforeEach
    void setUp() {
        TestTokens.register(jwtDecoder);
    }

    @AfterEach
    void closeConnections() {
        opened.forEach(client -> client.socket.abort());
        http.close();
    }

    @Test
    void bookingInOneSessionUpdatesTheOther() throws Exception {
        createRoom(901);
        Client anna = signedIn(ANNA);
        Client jan = signedIn(JAN);
        Client admin = signedIn(ADMIN);
        assertThat(freeRooms(JAN, FROM, FROM.plusDays(3))).contains(901);

        JsonNode booked = send(ANNA, "POST", "/api/reservations", """
                {"roomNumber": 901, "checkIn": "%s", "checkOut": "%s"}""".formatted(FROM, FROM.plusDays(3)), 201);
        String code = booked.path("code").asString();

        // Jan dowiaduje się o zajętym terminie, bez kodu i danych gościa, i od razu widzi to przez HTTP.
        assertThat(jan.next()).isEqualTo(availability(901, FROM, FROM.plusDays(3)));
        assertThat(freeRooms(JAN, FROM, FROM.plusDays(3))).doesNotContain(901);
        String reservationChanged = "{\"type\":\"reservationChanged\",\"code\":\"" + code + "\"}";
        assertThat(anna.next(2)).containsExactlyInAnyOrder(
                reservationChanged, availability(901, FROM, FROM.plusDays(3)));
        assertThat(admin.next(2)).containsExactlyInAnyOrder(
                reservationChanged, availability(901, FROM, FROM.plusDays(3)));

        // Zmiana terminu: stary termin wolny, nowy zajęty.
        send(ANNA, "PUT", "/api/reservations/" + code + "/dates", """
                {"checkIn": "%s", "checkOut": "%s"}""".formatted(FROM.plusDays(10), FROM.plusDays(12)), 200);
        assertThat(jan.next(2)).containsExactlyInAnyOrder(
                availability(901, FROM, FROM.plusDays(3)),
                availability(901, FROM.plusDays(10), FROM.plusDays(12)));
        assertThat(freeRooms(JAN, FROM, FROM.plusDays(3))).contains(901);
        assertThat(jan.quiet()).as("Jan nie dostaje zdarzeń o cudzej rezerwacji").isTrue();

        // Jan traci połączenie, Anna anuluje; po powrocie Jan pobiera aktualny stan i znowu dostaje zdarzenia.
        jan.socket.abort();
        send(ANNA, "POST", "/api/reservations/" + code + "/cancel", null, 200);
        Client janAgain = signedIn(JAN);
        assertThat(freeRooms(JAN, FROM.plusDays(10), FROM.plusDays(12))).contains(901);
        send(ADMIN, "DELETE", "/api/admin/rooms/901", null, 204);
        assertThat(janAgain.next()).isEqualTo("{\"type\":\"roomChanged\",\"roomNumber\":901,\"change\":\"DELETED\"}");
    }

    @Test
    void roomEditedByAdminReachesGuests() throws Exception {
        Client jan = signedIn(JAN);

        createRoom(902);
        assertThat(jan.next()).isEqualTo("{\"type\":\"roomChanged\",\"roomNumber\":902,\"change\":\"CREATED\"}");
        send(ADMIN, "PUT", "/api/admin/rooms/902", """
                {"type": "SUITE", "pricePerNight": 777, "description": "Po remoncie"}""", 200);
        assertThat(jan.next()).isEqualTo("{\"type\":\"roomChanged\",\"roomNumber\":902,\"change\":\"UPDATED\"}");
        assertThat(send(JAN, "GET", "/api/rooms/902", null, 200).path("pricePerNight").asInt()).isEqualTo(777);
    }

    @Test
    void rolledBackChangeSendsNothing() throws Exception {
        createRoom(903);
        Client admin = signedIn(ADMIN);

        transactions.executeWithoutResult(status -> {
            reservations.create(Fixtures.ANNA, 903, FROM, FROM.plusDays(1));
            status.setRollbackOnly();
        });

        assertThat(admin.quiet()).isTrue();
        assertThat(freeRooms(JAN, FROM, FROM.plusDays(1))).contains(903);
    }

    @Test
    void connectionWithoutTokenGetsNoEventsAndIsClosed() throws Exception {
        Client silent = connect("http://localhost:3000");
        createRoom(904);

        assertThat(silent.closeCode()).isEqualTo(RealtimeSessions.UNAUTHORIZED);
        assertThat(silent.messages).isEmpty();
    }

    @Test
    void wrongTokensAndMessagesCloseTheConnection() throws Exception {
        assertThat(connect(null).authenticate("podrobiony").closeCode()).isEqualTo(RealtimeSessions.UNAUTHORIZED);
        assertThat(connect(null).authenticate(NO_ROLES).closeCode()).isEqualTo(RealtimeSessions.FORBIDDEN);
        assertThat(connect(null).text("to nie json").closeCode()).isEqualTo(1007);
        assertThat(connect(null).text("null").closeCode()).isEqualTo(1007);
        assertThat(signedIn(ANNA).authenticate(JAN).closeCode()).isEqualTo(RealtimeSessions.FORBIDDEN);

        willThrow(new JwtException("Keycloak nie odpowiada")).given(jwtDecoder).decode("bez-keycloaka");
        assertThat(connect(null).authenticate("bez-keycloaka").closeCode()).isEqualTo(1011);
    }

    @Test
    void connectionLivesAsLongAsTheTokenUnlessItIsRenewed() throws Exception {
        Instant soon = Instant.now().plusSeconds(3);
        willReturn(TestTokens.copy(ANNA, "krotki", soon)).given(jwtDecoder).decode("krotki");
        Client expiring = connect(null).authenticate("krotki");
        Client renewed = connect(null).authenticate("krotki");
        assertThat(expiring.next()).contains("\"authenticated\"");
        assertThat(renewed.next()).contains("\"authenticated\"");
        renewed.authenticate(ANNA);
        assertThat(renewed.next()).contains("\"authenticated\"");

        assertThat(expiring.closeCode()).isEqualTo(RealtimeSessions.UNAUTHORIZED);
        assertThat(Instant.now()).isAfterOrEqualTo(soon.minusMillis(100));
        createRoom(905);
        assertThat(renewed.next()).contains("\"roomChanged\"");
    }

    @Test
    void foreignWebsiteCannotConnect() {
        CompletionException error = catchThrowableOfType(CompletionException.class, () -> connect("http://evil.example"));

        assertThat(error).hasCauseInstanceOf(WebSocketHandshakeException.class);
        assertThat(((WebSocketHandshakeException) error.getCause()).getResponse().statusCode()).isEqualTo(403);
    }

    private void createRoom(int number) throws Exception {
        send(ADMIN, "POST", "/api/admin/rooms", """
                {"number": %d, "type": "DOUBLE", "pricePerNight": 300, "description": "Testowy"}""".formatted(number), 201);
    }

    private List<Integer> freeRooms(String token, LocalDate checkIn, LocalDate checkOut) throws Exception {
        return send(token, "GET", "/api/rooms?checkIn=" + checkIn + "&checkOut=" + checkOut, null, 200)
                .valueStream().map(room -> room.path("number").asInt()).toList();
    }

    private JsonNode send(String token, String method, String path, String body, int expectedStatus) throws Exception {
        HttpResponse<String> response = http.send(HttpRequest.newBuilder(URI.create("http://localhost:" + port + path))
                .header("Authorization", "Bearer " + token)
                .header("Content-Type", "application/json")
                .method(method, body == null
                        ? HttpRequest.BodyPublishers.noBody() : HttpRequest.BodyPublishers.ofString(body))
                .build(), HttpResponse.BodyHandlers.ofString());
        assertThat(response.statusCode()).as(response.body()).isEqualTo(expectedStatus);
        return json.readTree(response.body().isEmpty() ? "null" : response.body());
    }

    private static String availability(int room, LocalDate from, LocalDate to) {
        return "{\"type\":\"availabilityChanged\",\"roomNumber\":%d,\"from\":\"%s\",\"to\":\"%s\"}"
                .formatted(room, from, to);
    }

    private Client signedIn(String token) throws Exception {
        Client client = connect("http://localhost:3000").authenticate(token);
        assertThat(client.next()).contains("\"type\":\"authenticated\"").contains("\"expiresAt\"");
        return client;
    }

    private Client connect(String origin) {
        Client client = new Client();
        WebSocket.Builder builder = http.newWebSocketBuilder();
        if (origin != null) {
            builder.header("Origin", origin);
        }
        client.socket = builder.buildAsync(URI.create("ws://localhost:" + port + "/api/ws"), client).join();
        opened.add(client);
        return client;
    }

    /** Jedna sesja aplikacji: zbiera odebrane wiadomości i kod zamknięcia. */
    private static final class Client implements WebSocket.Listener {

        private final BlockingQueue<String> messages = new LinkedBlockingQueue<>();
        private final CompletableFuture<Integer> closed = new CompletableFuture<>();
        private final StringBuilder partial = new StringBuilder();
        private WebSocket socket;

        Client authenticate(String token) {
            return text("{\"type\": \"authenticate\", \"token\": \"" + token + "\"}");
        }

        Client text(String message) {
            socket.sendText(message, true).join();
            return this;
        }

        String next() throws InterruptedException {
            String message = messages.poll(5, TimeUnit.SECONDS);
            assertThat(message).as("wiadomość WebSocket w ciągu 5 s").isNotNull();
            return message;
        }

        List<String> next(int count) throws InterruptedException {
            List<String> result = new ArrayList<>();
            for (int i = 0; i < count; i++) {
                result.add(next());
            }
            return result;
        }

        boolean quiet() throws InterruptedException {
            return messages.poll(700, TimeUnit.MILLISECONDS) == null;
        }

        int closeCode() throws Exception {
            return closed.get(6, TimeUnit.SECONDS);
        }

        @Override
        public CompletionStage<?> onText(WebSocket webSocket, CharSequence data, boolean last) {
            partial.append(data);
            if (last) {
                messages.add(partial.toString());
                partial.setLength(0);
            }
            webSocket.request(1);
            return null;
        }

        @Override
        public CompletionStage<?> onClose(WebSocket webSocket, int statusCode, String reason) {
            closed.complete(statusCode);
            return null;
        }
    }
}
