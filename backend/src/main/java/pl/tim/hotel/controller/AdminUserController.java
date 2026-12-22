package pl.tim.hotel.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import pl.tim.hotel.dto.UserResponse;
import pl.tim.hotel.service.KeycloakDirectory;

import java.util.List;

@RestController
@RequestMapping("/api/admin/users")
@PreAuthorize("hasRole('ADMIN')")
@Tag(name = "Administrator – użytkownicy")
public class AdminUserController {

    private final KeycloakDirectory directory;

    public AdminUserController(KeycloakDirectory directory) {
        this.directory = directory;
    }

    @GetMapping
    @Operation(summary = "Konta gości i administratorów hotelu, również bez rezerwacji")
    public List<UserResponse> all() {
        return directory.users();
    }
}
