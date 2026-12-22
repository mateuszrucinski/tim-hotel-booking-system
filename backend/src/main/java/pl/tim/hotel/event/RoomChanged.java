package pl.tim.hotel.event;

/** Zdarzenie wewnętrzne: administrator dodał, zmienił lub usunął pokój. */
public record RoomChanged(int roomNumber, Change change) {

    public enum Change { CREATED, UPDATED, DELETED }
}
