package pl.tim.hotel.room;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.math.BigDecimal;

@Entity
@Table(name = "rooms")
class RoomEntity {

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

    static RoomEntity from(Room room) {
        RoomEntity entity = new RoomEntity();
        entity.number = room.number();
        entity.type = room.type();
        entity.pricePerNight = room.pricePerNight();
        entity.description = room.description();
        return entity;
    }

    Room toDomain() {
        return new Room(number, type, pricePerNight, description);
    }
}

