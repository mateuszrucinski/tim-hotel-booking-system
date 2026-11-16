package pl.mati.hotel_booking_system.service;

import org.springframework.stereotype.Service;
import pl.mati.hotel_booking_system.entity.HotelUser;
import pl.mati.hotel_booking_system.repository.UserRepository;
import pl.mati.hotel_booking_system.util.UserRole;

import java.util.List;

@Service
public class UserService {

    private final UserRepository userRepository;

    public UserService(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    public List<HotelUser> getAllUsers() {
        return userRepository.findAll();
    }

    public List<HotelUser> getAllGuests() {
        return userRepository.findAll().stream()
                .filter(user -> user.getUserRole() == UserRole.GUEST)
                .toList();
    }

    public List<HotelUser> getAllAdmins() {
        return userRepository.findAll().stream()
                .filter(user -> user.getUserRole() == UserRole.ADMIN)
                .toList();
    }

    public void saveUser(HotelUser user) {
        userRepository.save(user);
    }

    public void deleteUser(Long id) {
        userRepository.deleteById(id);
    }
}
