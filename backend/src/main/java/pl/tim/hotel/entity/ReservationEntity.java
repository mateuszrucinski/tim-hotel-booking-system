package pl.tim.hotel.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import pl.tim.hotel.model.Reservation;
import pl.tim.hotel.model.ReservationStatus;
import pl.tim.hotel.model.RoomType;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

@Entity
@Table(name = "reservations")
public class ReservationEntity {

    @Id
    @Column(length = 32)
    private String code;

    @Column(name = "room_number", nullable = false)
    private int roomNumber;

    @Enumerated(EnumType.STRING)
    @Column(name = "room_type", nullable = false, length = 20)
    private RoomType roomType;

    @Column(name = "guest_id", nullable = false, length = 128)
    private String guestId;

    @Column(name = "guest_email", nullable = false)
    private String guestEmail;

    @Column(name = "guest_name", nullable = false)
    private String guestName;

    @Column(name = "check_in", nullable = false)
    private LocalDate checkIn;

    @Column(name = "check_out", nullable = false)
    private LocalDate checkOut;

    @Column(name = "total_price", nullable = false, precision = 12, scale = 2)
    private BigDecimal totalPrice;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ReservationStatus status;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected ReservationEntity() {
    }

    public static ReservationEntity from(Reservation reservation) {
        ReservationEntity entity = new ReservationEntity();
        entity.code = reservation.code();
        entity.roomNumber = reservation.roomNumber();
        entity.roomType = reservation.roomType();
        entity.guestId = reservation.guestId();
        entity.guestEmail = reservation.guestEmail();
        entity.guestName = reservation.guestName();
        entity.checkIn = reservation.checkIn();
        entity.checkOut = reservation.checkOut();
        entity.totalPrice = reservation.totalPrice();
        entity.status = reservation.status();
        entity.createdAt = reservation.createdAt();
        return entity;
    }

    public Reservation toDomain() {
        return new Reservation(
                code, roomNumber, roomType, guestId, guestEmail, guestName,
                checkIn, checkOut, totalPrice, status, createdAt);
    }
}

