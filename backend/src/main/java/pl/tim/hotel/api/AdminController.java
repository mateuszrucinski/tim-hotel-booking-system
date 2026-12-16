package pl.tim.hotel.api;

import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Przykład endpointu tylko dla administratora. {@code /api/admin/**} jest chronione w
 * {@code SecurityConfig}, a {@code @PreAuthorize} pokazuje ten sam wzorzec na poziomie metody
 * – tak jak w projekcie wzorcowym, np. {@code @PreAuthorize("hasRole('ADMIN')")} przy dodawaniu pokoju.
 */
@RestController
@RequestMapping("/api/admin")
public class AdminController {

    public record PingResponse(String status, String adminId) {
    }

    @GetMapping("/ping")
    @PreAuthorize("hasRole('ADMIN')")
    public PingResponse ping(JwtAuthenticationToken authentication) {
        return new PingResponse("ok", authentication.getName());
    }
}
