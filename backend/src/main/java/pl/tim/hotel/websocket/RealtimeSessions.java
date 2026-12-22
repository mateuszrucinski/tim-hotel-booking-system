package pl.tim.hotel.websocket;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.DisposableBean;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.PingMessage;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.ConcurrentWebSocketSessionDecorator;
import pl.tim.hotel.security.CurrentUser;
import pl.tim.hotel.websocket.RealtimeMessage.Authenticated;
import tools.jackson.databind.json.JsonMapper;

import java.io.IOException;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.ScheduledThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.function.Predicate;

/**
 * Otwarte połączenia WebSocket: kto jest po drugiej stronie i do kiedy ważny jest jego token.
 *
 * <p>Połączenie bez tokena nie dostaje żadnych zdarzeń i jest zamykane po {@code app.websocket.auth-timeout},
 * a po wygaśnięciu tokena jest zamykane, chyba że aplikacja wcześniej przyśle nowy.
 */
@Component
public class RealtimeSessions implements DisposableBean {

    /** Brak tokena, token niepoprawny albo wygasły – aplikacja powinna odświeżyć token i połączyć się ponownie. */
    static final int UNAUTHORIZED = 4401;
    /** Konto bez roli hotelowej albo próba zmiany użytkownika na tym samym połączeniu. */
    static final int FORBIDDEN = 4403;

    private static final Logger log = LoggerFactory.getLogger(RealtimeSessions.class);

    private static final int SEND_TIME_LIMIT_MS = 5_000;
    private static final int SEND_BUFFER_BYTES = 64 * 1024;
    /** Częściej niż domyślne 60 s bezczynności, po których nginx zrywa połączenie. */
    private static final int PING_SECONDS = 25;

    private final Map<String, Client> clients = new ConcurrentHashMap<>();
    private final JsonMapper json;
    private final Duration authTimeout;

    /** Wysyłka poza wątkiem żądania HTTP, żeby wolny odbiorca nie opóźniał cudzej rezerwacji. */
    private final ExecutorService sender = Executors.newVirtualThreadPerTaskExecutor();
    private final ScheduledThreadPoolExecutor timer = new ScheduledThreadPoolExecutor(1,
            Thread.ofPlatform().daemon().name("websocket-timer").factory());

    public RealtimeSessions(JsonMapper json, @Value("${app.websocket.auth-timeout:10s}") Duration authTimeout) {
        this.json = json;
        this.authTimeout = authTimeout;
        timer.setRemoveOnCancelPolicy(true);
        timer.scheduleAtFixedRate(() -> clients.values().forEach(client -> send(client, new PingMessage())),
                PING_SECONDS, PING_SECONDS, TimeUnit.SECONDS);
    }

    void connect(WebSocketSession session) {
        Client client = new Client(
                new ConcurrentWebSocketSessionDecorator(session, SEND_TIME_LIMIT_MS, SEND_BUFFER_BYTES));
        clients.put(session.getId(), client);
        client.closeAfter(authTimeout, "Brak tokena");
    }

    /** Zapisuje użytkownika połączenia; wywołane ponownie z nowym tokenem przedłuża je. */
    void authenticate(String sessionId, CurrentUser user, Instant expiresAt) {
        Client client = clients.get(sessionId);
        if (client == null) {
            return;
        }
        if (client.user != null && !client.user.id().equals(user.id())) {
            close(sessionId, new CloseStatus(FORBIDDEN, "Token innego użytkownika"));
            return;
        }
        client.user = user;
        // Ważność tokena to prawdziwy czas, a nie zegar hotelu (Clock), który służy do dat pobytu.
        client.closeAfter(Duration.between(Instant.now(), expiresAt), "Token wygasł");
        send(client, text(new Authenticated(expiresAt)));
    }

    void disconnect(String sessionId) {
        Client client = clients.remove(sessionId);
        if (client != null) {
            client.cancelDeadline();
        }
    }

    void close(String sessionId, CloseStatus status) {
        Client client = clients.get(sessionId);
        if (client != null) {
            client.close(status);
        }
    }

    public void sendToAll(RealtimeMessage message) {
        sendTo(user -> true, message);
    }

    public void sendToOwnerAndAdmins(String ownerId, RealtimeMessage message) {
        sendTo(user -> user.canAccess(ownerId), message);
    }

    private void sendTo(Predicate<CurrentUser> recipients, RealtimeMessage message) {
        TextMessage text = text(message);
        for (Client client : clients.values()) {
            CurrentUser user = client.user;
            if (user != null && recipients.test(user)) {
                send(client, text);
            }
        }
    }

    private TextMessage text(RealtimeMessage message) {
        return new TextMessage(json.writeValueAsString(message));
    }

    private void send(Client client, WebSocketMessage<?> message) {
        sender.execute(() -> {
            try {
                if (client.session.isOpen()) {
                    client.session.sendMessage(message);
                }
            } catch (IOException | RuntimeException e) {
                // Zerwane lub zbyt wolne połączenie. Aplikacja połączy się ponownie i pobierze dane przez HTTP.
                log.debug("Zamykam połączenie WebSocket {}: {}", client.session.getId(), e.toString());
                client.close(CloseStatus.SESSION_NOT_RELIABLE);
            }
        });
    }

    @Override
    public void destroy() {
        timer.shutdownNow();
        sender.shutdown();
    }

    private final class Client {

        private final WebSocketSession session;
        private volatile CurrentUser user;
        private Future<?> deadline;

        private Client(WebSocketSession session) {
            this.session = session;
        }

        private synchronized void closeAfter(Duration delay, String reason) {
            cancelDeadline();
            deadline = timer.schedule(() -> sender.execute(() -> close(new CloseStatus(UNAUTHORIZED, reason))),
                    Math.max(0, delay.toMillis()), TimeUnit.MILLISECONDS);
        }

        private synchronized void cancelDeadline() {
            if (deadline != null) {
                deadline.cancel(false);
            }
        }

        private void close(CloseStatus status) {
            user = null; // od razu przestaje dostawać zdarzenia
            try {
                session.close(status);
            } catch (IOException | RuntimeException e) {
                log.debug("Połączenie WebSocket {} było już zerwane: {}", session.getId(), e.toString());
            }
        }
    }
}
