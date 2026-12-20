CREATE TABLE rooms (
    number INTEGER PRIMARY KEY,
    type VARCHAR(20) NOT NULL,
    price_per_night NUMERIC(10, 2) NOT NULL,
    description VARCHAR(500) NOT NULL
);

CREATE TABLE reservations (
    code VARCHAR(32) PRIMARY KEY,
    room_number INTEGER NOT NULL,
    room_type VARCHAR(20) NOT NULL,
    guest_id VARCHAR(128) NOT NULL,
    guest_email VARCHAR(255) NOT NULL,
    guest_name VARCHAR(255) NOT NULL,
    check_in DATE NOT NULL,
    check_out DATE NOT NULL,
    total_price NUMERIC(12, 2) NOT NULL,
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL
);

CREATE INDEX idx_reservations_guest_id ON reservations (guest_id);
CREATE INDEX idx_reservations_room_number ON reservations (room_number);

CREATE SEQUENCE reservation_code_seq START WITH 1001 INCREMENT BY 1;

