package pl.tim.hotel.controller;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import pl.tim.hotel.repository.InMemoryReservationRepository;
import pl.tim.hotel.repository.InMemoryRoomRepository;
import pl.tim.hotel.support.ApiTest;
import pl.tim.hotel.support.Fixtures;
import pl.tim.hotel.support.TestTokens;

import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.endsWith;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static pl.tim.hotel.support.Fixtures.day;
import static pl.tim.hotel.support.TestTokens.ADMIN;
import static pl.tim.hotel.support.TestTokens.ANNA;
import static pl.tim.hotel.support.TestTokens.JAN;
import static pl.tim.hotel.support.TestTokens.as;

/** Kontrakt REST API: adresy, kody odpowiedzi i kształt JSON-a, na którym opiera się aplikacja Flutter. */
@ApiTest
class ApiContractTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private InMemoryRoomRepository rooms;

    @Autowired
    private InMemoryReservationRepository reservations;

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @BeforeEach
    void setUp() {
        TestTokens.register(jwtDecoder);
        reservations.deleteAll();
        rooms.deleteAll();
        rooms.save(Fixtures.SINGLE_101);
        rooms.save(Fixtures.DOUBLE_201);
    }

    @Test
    void listsRoomsAndFiltersByFreeTerm() throws Exception {
        mockMvc.perform(as(ANNA, get("/api/rooms")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].number").value(101))
                .andExpect(jsonPath("$[0].type").value("SINGLE"))
                .andExpect(jsonPath("$[0].pricePerNight").value(180))
                .andExpect(jsonPath("$[0].description").value("Pokój 101"))
                .andExpect(jsonPath("$[1].number").value(201));

        reserve(JAN, 201, day(2), day(5)).andExpect(status().isCreated());

        mockMvc.perform(as(ANNA, get("/api/rooms")
                        .param("checkIn", day(3).toString()).param("checkOut", day(4).toString())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].number").value(contains(101)));
        mockMvc.perform(as(ANNA, get("/api/rooms").param("type", "DOUBLE").param("maxPrice", "300")))
                .andExpect(jsonPath("$[*].number").value(contains(201)));
    }

    @Test
    void roomAvailabilityShowsOccupiedNightsWithoutGuestData() throws Exception {
        reserve(JAN, 201, day(2), day(5)).andExpect(status().isCreated());

        mockMvc.perform(as(ANNA, get("/api/rooms/201/availability")
                        .param("from", day(0).toString()).param("to", day(7).toString())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.roomNumber").value(201))
                .andExpect(jsonPath("$.from").value(day(0).toString()))
                .andExpect(jsonPath("$.to").value(day(7).toString()))
                .andExpect(jsonPath("$.occupied[0].checkIn").value(day(2).toString()))
                .andExpect(jsonPath("$.occupied[0].checkOut").value(day(5).toString()))
                .andExpect(jsonPath("$.occupied[0].guest").doesNotExist())
                .andExpect(jsonPath("$.occupied[0].code").doesNotExist())
                .andExpect(jsonPath("$.occupiedNights").value(
                        contains(day(2).toString(), day(3).toString(), day(4).toString())));
    }

    @Test
    void roomAvailabilityValidatesParameters() throws Exception {
        mockMvc.perform(as(ANNA, get("/api/rooms/201/availability").param("from", day(0).toString())))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("MISSING_PARAMETER"))
                .andExpect(jsonPath("$.detail").value("Brakuje parametru to."));
        mockMvc.perform(as(ANNA, get("/api/rooms/201/availability")
                        .param("from", day(5).toString()).param("to", day(1).toString())))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("RANGE_INVALID"));
        mockMvc.perform(as(ANNA, get("/api/rooms/999/availability")
                        .param("from", day(0).toString()).param("to", day(1).toString())))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("ROOM_NOT_FOUND"));
    }

    @Test
    void invalidSearchParametersGive400Problems() throws Exception {
        mockMvc.perform(as(ANNA, get("/api/rooms").param("checkIn", day(3).toString())))
                .andExpect(status().isBadRequest())
                .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_PROBLEM_JSON))
                .andExpect(jsonPath("$.code").value("STAY_INCOMPLETE"))
                .andExpect(jsonPath("$.detail").value("Podaj datę przyjazdu i datę wyjazdu."));
        mockMvc.perform(as(ANNA, get("/api/rooms").param("type", "PENTHOUSE")))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_PARAMETER"));
        mockMvc.perform(as(ANNA, get("/api/rooms").param("checkIn", "10.01.2027").param("checkOut", "2027-01-12")))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_PARAMETER"));
    }

    @Test
    void unknownRoomGives404() throws Exception {
        mockMvc.perform(as(ANNA, get("/api/rooms/999")))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.status").value(404))
                .andExpect(jsonPath("$.title").value("Nie znaleziono"))
                .andExpect(jsonPath("$.code").value("ROOM_NOT_FOUND"))
                .andExpect(jsonPath("$.instance").value("/api/rooms/999"));
    }

    @Test
    void guestBooksRoomAndSeesItInOwnList() throws Exception {
        reserve(ANNA, 201, day(2), day(5))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", endsWith("/api/reservations/HP-1001")))
                .andExpect(jsonPath("$.code").value("HP-1001"))
                .andExpect(jsonPath("$.roomNumber").value(201))
                .andExpect(jsonPath("$.roomType").value("DOUBLE"))
                .andExpect(jsonPath("$.checkIn").value(day(2).toString()))
                .andExpect(jsonPath("$.checkOut").value(day(5).toString()))
                .andExpect(jsonPath("$.nights").value(3))
                .andExpect(jsonPath("$.totalPrice").value(870))
                .andExpect(jsonPath("$.status").value("ACTIVE"))
                .andExpect(jsonPath("$.guest.id").value("anna-id"))
                .andExpect(jsonPath("$.guest.email").value("anna@example.com"))
                .andExpect(jsonPath("$.guest.name").value("Anna Kowalska"))
                .andExpect(jsonPath("$.createdAt").exists());

        mockMvc.perform(as(ANNA, get("/api/reservations")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[*].code").value(contains("HP-1001")));
        mockMvc.perform(as(JAN, get("/api/reservations")))
                .andExpect(jsonPath("$").isEmpty());
    }

    @Test
    void doubleBookingGives409() throws Exception {
        reserve(ANNA, 201, day(2), day(5)).andExpect(status().isCreated());

        reserve(JAN, 201, day(4), day(6))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.title").value("Konflikt"))
                .andExpect(jsonPath("$.code").value("ROOM_UNAVAILABLE"))
                .andExpect(jsonPath("$.detail").value("Pokój 201 jest już zajęty w wybranym terminie."));
    }

    @Test
    void missingFieldsGive400WithFieldErrors() throws Exception {
        mockMvc.perform(as(ANNA, post("/api/reservations"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"roomNumber\": 0, \"checkOut\": \"" + day(3) + "\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.errors.roomNumber").value("Numer pokoju musi być dodatni."))
                .andExpect(jsonPath("$.errors.checkIn").value("Podaj datę przyjazdu."));
    }

    @Test
    void malformedJsonGives400() throws Exception {
        mockMvc.perform(as(ANNA, post("/api/reservations"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"roomNumber\": 201, \"checkIn\": \"jutro\", \"checkOut\": \"2027-01-12\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("MALFORMED_REQUEST"));
    }

    @Test
    void someoneElsesReservationLooksMissingButAdminSeesIt() throws Exception {
        reserve(ANNA, 201, day(2), day(5)).andExpect(status().isCreated());

        mockMvc.perform(as(JAN, get("/api/reservations/HP-1001")))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("RESERVATION_NOT_FOUND"));
        mockMvc.perform(as(JAN, post("/api/reservations/HP-1001/cancel")))
                .andExpect(status().isNotFound());
        mockMvc.perform(as(ADMIN, get("/api/reservations/HP-1001")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.guest.email").value("anna@example.com"));
    }

    @Test
    void guestCancelsOnce() throws Exception {
        reserve(ANNA, 201, day(2), day(5)).andExpect(status().isCreated());

        mockMvc.perform(as(ANNA, post("/api/reservations/HP-1001/cancel")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CANCELLED"));
        mockMvc.perform(as(ANNA, post("/api/reservations/HP-1001/cancel")))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("RESERVATION_NOT_CANCELLABLE"));
    }

    @Test
    void guestChangesReservationDates() throws Exception {
        reserve(ANNA, 201, day(2), day(5)).andExpect(status().isCreated());
        reserve(JAN, 201, day(8), day(10)).andExpect(status().isCreated());

        changeDates(ANNA, "HP-1001", day(3), day(8))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value("HP-1001"))
                .andExpect(jsonPath("$.roomNumber").value(201))
                .andExpect(jsonPath("$.checkIn").value(day(3).toString()))
                .andExpect(jsonPath("$.checkOut").value(day(8).toString()))
                .andExpect(jsonPath("$.nights").value(5))
                .andExpect(jsonPath("$.totalPrice").value(1450))
                .andExpect(jsonPath("$.status").value("ACTIVE"));

        changeDates(ANNA, "HP-1001", day(3), day(9))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("ROOM_UNAVAILABLE"));
        changeDates(JAN, "HP-1001", day(20), day(21)).andExpect(status().isNotFound());
        mockMvc.perform(as(ANNA, put("/api/reservations/HP-1001/dates"))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"checkIn\": \"" + day(3) + "\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors.checkOut").value("Podaj datę wyjazdu."));
    }

    @Test
    void guestChecksInOnArrivalDayAndChecksOut() throws Exception {
        reserve(ANNA, 101, day(0), day(2)).andExpect(status().isCreated());
        reserve(ANNA, 201, day(3), day(5)).andExpect(status().isCreated());

        mockMvc.perform(as(ANNA, post("/api/reservations/HP-1002/check-in")))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CHECK_IN_OUTSIDE_STAY"));
        mockMvc.perform(as(ANNA, post("/api/reservations/HP-1001/check-in")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CHECKED_IN"));
        mockMvc.perform(as(ANNA, post("/api/reservations/HP-1001/check-out")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CHECKED_OUT"));
    }

    @Test
    void adminManagesRoomsAndGuestCannot() throws Exception {
        String newRoom = "{\"number\": 401, \"type\": \"SUITE\", \"pricePerNight\": 650, \"description\": \" Taras \"}";

        mockMvc.perform(as(ANNA, post("/api/admin/rooms")).contentType(MediaType.APPLICATION_JSON).content(newRoom))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("FORBIDDEN"));

        mockMvc.perform(as(ADMIN, post("/api/admin/rooms")).contentType(MediaType.APPLICATION_JSON).content(newRoom))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", endsWith("/api/rooms/401")))
                .andExpect(jsonPath("$.description").value("Taras"));
        mockMvc.perform(as(ADMIN, post("/api/admin/rooms")).contentType(MediaType.APPLICATION_JSON).content(newRoom))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("ROOM_NUMBER_TAKEN"));

        mockMvc.perform(as(ADMIN, put("/api/admin/rooms/401")).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"type\": \"DOUBLE\", \"pricePerNight\": 399.99, \"description\": \"Po remoncie\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.number").value(401))
                .andExpect(jsonPath("$.pricePerNight").value(399.99));

        mockMvc.perform(as(ADMIN, delete("/api/admin/rooms/401")))
                .andExpect(status().isNoContent());
        mockMvc.perform(as(ANNA, get("/api/rooms/401")))
                .andExpect(status().isNotFound());
    }

    @Test
    void roomValidationMessagesArePolish() throws Exception {
        mockMvc.perform(as(ADMIN, post("/api/admin/rooms")).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"number\": 12345, \"pricePerNight\": 0.5, \"description\": \" \"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors.number").value("Numer pokoju może mieć najwyżej 4 cyfry."))
                .andExpect(jsonPath("$.errors.type").value("Wybierz typ pokoju."))
                .andExpect(jsonPath("$.errors.pricePerNight").value("Cena za noc musi wynosić co najmniej 1 zł."))
                .andExpect(jsonPath("$.errors.description").value("Podaj opis pokoju."));
    }

    @Test
    void roomWithActiveReservationCannotBeDeleted() throws Exception {
        reserve(ANNA, 201, day(2), day(5)).andExpect(status().isCreated());

        mockMvc.perform(as(ADMIN, delete("/api/admin/rooms/201")))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("ROOM_HAS_RESERVATIONS"));
    }

    @Test
    void adminListsAllReservationsWithFilters() throws Exception {
        reserve(ANNA, 201, day(2), day(5)).andExpect(status().isCreated());
        reserve(JAN, 101, day(1), day(3)).andExpect(status().isCreated());
        mockMvc.perform(as(JAN, post("/api/reservations/HP-1002/cancel"))).andExpect(status().isOk());

        mockMvc.perform(as(ADMIN, get("/api/admin/reservations")))
                .andExpect(jsonPath("$[*].code").value(contains("HP-1002", "HP-1001")));
        mockMvc.perform(as(ADMIN, get("/api/admin/reservations").param("status", "ACTIVE")))
                .andExpect(jsonPath("$[*].code").value(contains("HP-1001")));
        mockMvc.perform(as(ADMIN, get("/api/admin/reservations").param("roomNumber", "101")))
                .andExpect(jsonPath("$[*].guest.email").value(contains("jan@example.com")));
    }

    private ResultActions changeDates(String token, String code, java.time.LocalDate checkIn, java.time.LocalDate checkOut)
            throws Exception {
        return mockMvc.perform(as(token, put("/api/reservations/" + code + "/dates"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"checkIn\": \"%s\", \"checkOut\": \"%s\"}".formatted(checkIn, checkOut)));
    }

    private ResultActions reserve(String token, int room, java.time.LocalDate checkIn, java.time.LocalDate checkOut)
            throws Exception {
        return mockMvc.perform(as(token, post("/api/reservations"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"roomNumber\": %d, \"checkIn\": \"%s\", \"checkOut\": \"%s\"}".formatted(room, checkIn, checkOut)));
    }
}
