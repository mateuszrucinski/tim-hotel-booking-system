package pl.tim.hotel.security;

import java.util.Arrays;
import java.util.Optional;

/**
 * Role aplikacji. W Keycloaku są to role realmu o tych samych nazwach
 * ({@code GUEST}, {@code ADMIN}); w Spring Security stają się uprawnieniami
 * {@code ROLE_GUEST} / {@code ROLE_ADMIN}, więc działa {@code hasRole('ADMIN')}.
 */
public enum HotelRole {
    GUEST,
    ADMIN;

    public String authority() {
        return "ROLE_" + name();
    }

    /** Dopasowuje nazwę roli z tokena bez względu na wielkość liter; inne role (np. offline_access) pomija. */
    public static Optional<HotelRole> fromKeycloakRole(String role) {
        if (role == null) {
            return Optional.empty();
        }
        return Arrays.stream(values())
                .filter(r -> r.name().equalsIgnoreCase(role.trim()))
                .findFirst();
    }
}
