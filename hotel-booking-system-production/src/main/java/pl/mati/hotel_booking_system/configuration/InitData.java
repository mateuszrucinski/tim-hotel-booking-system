package pl.mati.hotel_booking_system.configuration;

import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import pl.mati.hotel_booking_system.entity.Room;
import pl.mati.hotel_booking_system.repository.RoomRepository;
import pl.mati.hotel_booking_system.util.RoomState;
import pl.mati.hotel_booking_system.util.RoomType;

@Configuration
public class InitData {

    @Bean
    public CommandLineRunner loadData(RoomRepository roomRepository) {
        return args -> {
            Room room = new Room();
            room.setRoomType(RoomType.SINGLE);
            room.setPrice(19.12F);
            room.setState(RoomState.AVAILABLE);
            roomRepository.save(room);

            Room room2 = new Room();
            room2.setRoomType(RoomType.DOUBLE);
            room2.setPrice(20.00F);
            room2.setState(RoomState.OCCUPIED);
            roomRepository.save(room2);

            Room room3 = new Room();
            room3.setRoomType(RoomType.SINGLE);
            room3.setPrice(80.50F);
            room3.setState(RoomState.AVAILABLE);
            roomRepository.save(room3);

            Room room4 = new Room();
            room4.setRoomType(RoomType.DOUBLE);
            room4.setPrice(30.50F);
            room4.setState(RoomState.AVAILABLE);
            roomRepository.save(room4);

            Room room5 = new Room();
            room5.setRoomType(RoomType.SUITE);
            room5.setPrice(50.50F);
            room5.setState(RoomState.AVAILABLE);
            roomRepository.save(room5);

            Room room6 = new Room();
            room6.setRoomType(RoomType.DOUBLE);
            room6.setPrice(70.50F);
            room6.setState(RoomState.AVAILABLE);
            roomRepository.save(room6);

            Room room7 = new Room();
            room7.setRoomType(RoomType.SINGLE);
            room7.setPrice(100.50F);
            room7.setState(RoomState.AVAILABLE);
            roomRepository.save(room7);

            Room room8 = new Room();
            room8.setRoomType(RoomType.DOUBLE);
            room8.setPrice(80.50F);
            room8.setState(RoomState.AVAILABLE);
            roomRepository.save(room8);
        };
    }
}