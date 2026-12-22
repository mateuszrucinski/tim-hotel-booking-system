package pl.tim.hotel.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import pl.tim.hotel.model.Room;
import pl.tim.hotel.model.RoomType;

import java.math.BigDecimal;

@Entity
@Table(name = "rooms")
public class RoomEntity {

    @Id
    private int number;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private RoomType type;

    @Column(name = "price_per_night", nullable = false, precision = 10, scale = 2)
    private BigDecimal pricePerNight;

    @Column(nullable = false, length = 500)
    private String description;

    protected RoomEntity() {
    }

    public static RoomEntity from(Room room) {
        RoomEntity entity = new RoomEntity();
        entity.number = room.number();
        entity.type = room.type();
        entity.pricePerNight = room.pricePerNight();
        entity.description = room.description();
        return entity;
    }

    public Room toDomain() {
        return new Room(number, type, pricePerNight, description);
    }
}

