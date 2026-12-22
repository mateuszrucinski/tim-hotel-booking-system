package pl.tim.hotel.websocket;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;
import pl.tim.hotel.security.CurrentUser;
import pl.tim.hotel.security.HotelRole;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

import java.util.Arrays;

/**
 * Obsługa połączenia {@code /api/ws}.
 *
 * <p>Przeglądarka nie potrafi dodać nagłówka {@code Authorization} do WebSocketu, a token w adresie
 * trafiałby do logów serwera. Dlatego aplikacja wysyła go w pierwszej wiadomości:
 * {@code {"type": "authenticate", "token": "<access token>"}}. Token sprawdza ten sam
 * {@link JwtDecoder} co przy żądaniach HTTP (podpis, wystawca, odbiorca, ważność).
 */
@Component
public class RealtimeHandler extends TextWebSocketHandler {

    /** Token Keycloaka ma zwykle 1–2 KB. */
    private static final int MAX_MESSAGE_BYTES = 16 * 1024;

    private static final Logger log = LoggerFactory.getLogger(RealtimeHandler.class);

    private final RealtimeSessions sessions;
    private final JwtDecoder jwtDecoder;
    private final JwtAuthenticationConverter jwtConverter;
    private final JsonMapper json;

    public RealtimeHandler(RealtimeSessions sessions, JwtDecoder jwtDecoder,
                           JwtAuthenticationConverter jwtConverter, JsonMapper json) {
        this.sessions = sessions;
        this.jwtDecoder = jwtDecoder;
        this.jwtConverter = jwtConverter;
        this.json = json;
    }

    private record ClientMessage(String type, String token) {
    }

    @Override
    public void afterConnectionEstablished(WebSocketSession session) {
        session.setTextMessageSizeLimit(MAX_MESSAGE_BYTES);
        sessions.connect(session);
    }

    @Override
    protected void handleTextMessage(WebSocketSession session, TextMessage message) {
        ClientMessage request = parse(message.getPayload());
        if (request == null || !"authenticate".equals(request.type()) || request.token() == null) {
            sessions.close(session.getId(), CloseStatus.BAD_DATA.withReason("Nieznana wiadomość"));
            return;
        }
        try {
            Jwt jwt = jwtDecoder.decode(request.token());
            JwtAuthenticationToken authentication = (JwtAuthenticationToken) jwtConverter.convert(jwt);
            if (!hasHotelRole(authentication)) {
                sessions.close(session.getId(), new CloseStatus(RealtimeSessions.FORBIDDEN, "Brak roli hotelowej"));
                return;
            }
            sessions.authenticate(session.getId(), CurrentUser.from(authentication), jwt.getExpiresAt());
        } catch (BadJwtException e) {
            sessions.close(session.getId(), new CloseStatus(RealtimeSessions.UNAUTHORIZED, "Niepoprawny token"));
        } catch (JwtException e) {
            // Tokena nie dało się sprawdzić, np. Keycloak nie odpowiada – to nie wina aplikacji.
            log.warn("Nie można sprawdzić tokena WebSocket: {}", e.getMessage());
            sessions.close(session.getId(), CloseStatus.SERVER_ERROR.withReason("Nie można sprawdzić tokena"));
        }
    }

    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        sessions.disconnect(session.getId());
    }

    private ClientMessage parse(String payload) {
        try {
            return json.readValue(payload, ClientMessage.class);
        } catch (JacksonException e) {
            return null;
        }
    }

    /** Ten sam warunek co dla {@code /api/**} w SecurityConfig: rola GUEST lub ADMIN. */
    private static boolean hasHotelRole(JwtAuthenticationToken authentication) {
        return authentication.getAuthorities().stream()
                .map(GrantedAuthority::getAuthority)
                .anyMatch(authority -> Arrays.stream(HotelRole.values())
                        .anyMatch(role -> role.authority().equals(authority)));
    }
}
