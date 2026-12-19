package pl.tim.hotel.user;

import io.swagger.v3.oas.annotations.media.Schema;

@Schema(description = "Profil użytkownika hotelu. ID odpowiada polu guest.id w rezerwacjach.")
public record UserResponse(String id, String name, String email, String role, boolean enabled) {
}
