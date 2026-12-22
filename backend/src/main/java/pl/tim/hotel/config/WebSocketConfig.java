package pl.tim.hotel.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.socket.config.annotation.EnableWebSocket;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketHandlerRegistry;
import pl.tim.hotel.websocket.RealtimeHandler;

/** Adres WebSocketu i strony, z których przeglądarka może się połączyć (te same co dla REST API). */
@Configuration
@EnableWebSocket
public class WebSocketConfig implements WebSocketConfigurer {

    public static final String PATH = "/api/ws";

    private final RealtimeHandler handler;
    private final String[] allowedOrigins;

    public WebSocketConfig(RealtimeHandler handler, @Value("${app.cors.allowed-origins}") String[] allowedOrigins) {
        this.handler = handler;
        this.allowedOrigins = allowedOrigins;
    }

    @Override
    public void registerWebSocketHandlers(WebSocketHandlerRegistry registry) {
        registry.addHandler(handler, PATH).setAllowedOrigins(allowedOrigins);
    }
}
