package pl.mati.hotel_booking_system.views.admin;

import com.vaadin.flow.component.Component;
import com.vaadin.flow.component.button.Button;
import com.vaadin.flow.component.checkbox.Checkbox;
import com.vaadin.flow.component.combobox.ComboBox;
import com.vaadin.flow.component.confirmdialog.ConfirmDialog;
import com.vaadin.flow.component.datetimepicker.DateTimePicker;
import com.vaadin.flow.component.dialog.Dialog;
import com.vaadin.flow.component.formlayout.FormLayout;
import com.vaadin.flow.component.html.Div;
import com.vaadin.flow.component.html.H2;
import com.vaadin.flow.component.html.H3;
import com.vaadin.flow.component.html.Paragraph;
import com.vaadin.flow.component.notification.Notification;
import com.vaadin.flow.component.orderedlayout.HorizontalLayout;
import com.vaadin.flow.component.orderedlayout.VerticalLayout;
import com.vaadin.flow.component.textfield.TextField;
import com.vaadin.flow.router.Route;
import jakarta.annotation.security.RolesAllowed;
import pl.mati.hotel_booking_system.entity.GuestRoom;
import pl.mati.hotel_booking_system.entity.HotelUser;
import pl.mati.hotel_booking_system.entity.Room;
import pl.mati.hotel_booking_system.service.GuestRoomService;
import pl.mati.hotel_booking_system.service.RoomService;
import pl.mati.hotel_booking_system.service.UserService;

import java.util.List;

@Route("admin/reservations")
@RolesAllowed("ADMIN")
public class AdminReservationsView extends VerticalLayout {

    private final Div reservationLayout = new Div();
    private List<GuestRoom> allReservations;

    public AdminReservationsView(GuestRoomService guestRoomService, RoomService roomService, UserService userService) {
        setSizeFull();
        setHeightFull();

        add(buildTopBar());

        Button addRerservationButton = new Button("Add New Reservation", e -> openReservationAddDialog(guestRoomService, roomService, userService));

        //flexbox reservation
        reservationLayout.addClassName("cards");
        reservationLayout.setWidthFull();
        H2 title = new H2("Reservations");
        updateReservations(guestRoomService, roomService, userService);
        add(title, addRerservationButton, buildFilterBar(guestRoomService, roomService, userService), reservationLayout);
    }

    private HorizontalLayout buildTopBar() {
        Button backButton = new Button("← Back", e -> getUI().ifPresent(ui -> ui.navigate("admin")));
        Button rooms = new Button("Rooms", e -> getUI().ifPresent(ui -> ui.navigate("admin/rooms")));
        Button reservations = new Button("Reservations", e -> getUI().ifPresent(ui -> ui.navigate("admin/reservations")));
        Button users = new Button("Users", e -> getUI().ifPresent(ui -> ui.navigate("admin/users")));

        HorizontalLayout navigation = new HorizontalLayout(backButton, rooms, reservations, users);
        navigation.setSpacing(true);
        navigation.setWrap(true);
        return navigation;
    }

    private Component buildFilterBar(GuestRoomService reservationService,
                                     RoomService roomService,
                                     UserService userService) {

        TextField userLoginSearch = new TextField("User login contains");
        userLoginSearch.setClearButtonVisible(true);

        ComboBox<Boolean> paidFilter = new ComboBox<>("Paid");
        paidFilter.setItems(Boolean.TRUE, Boolean.FALSE);
        paidFilter.setItemLabelGenerator(b -> b ? "Paid" : "Not paid");
        paidFilter.setClearButtonVisible(true);

        Button filterButton = new Button("Filter", e -> {
            filterReservations(
                    userLoginSearch.getValue(),
                    paidFilter.getValue(),
                    reservationService,
                    roomService,
                    userService
            );
        });
        filterButton.addClassName("big-round");

        FormLayout filterBar = new FormLayout(userLoginSearch, paidFilter, filterButton);
        filterBar.addClassName("filter-bar");
        filterBar.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("600px", 2),
                new FormLayout.ResponsiveStep("900px", 3)
        );

        return filterBar;
    }

    private void filterReservations(String loginPart,
                                    Boolean paid,
                                    GuestRoomService reservationService,
                                    RoomService roomService,
                                    UserService userService) {

        List<GuestRoom> filtered = allReservations.stream()
                .filter(reservation -> loginPart == null || loginPart.isEmpty()
                        || reservation.getGuest().getLogin().toLowerCase()
                        .contains(loginPart.toLowerCase()))
                .filter(r -> paid == null || r.isPaid() == paid)
                .toList();

        updateReservationsLayout(filtered, reservationService, roomService, userService);
    }


    private void openReservationAddDialog(GuestRoomService reservationService, RoomService roomService,
                                          UserService userService) {
        Dialog dialog = new Dialog();
        dialog.setWidth("800px");

        dialog.setHeaderTitle("Add new reservation");

        ComboBox<HotelUser> userField = new ComboBox<>("User");
        userField.setItems(userService.getAllGuests());
        userField.setItemLabelGenerator(HotelUser::getLogin);

        ComboBox<Room> roomField = new ComboBox<>("Room");
        roomField.setItems(roomService.getAllAvailableRooms());
        roomField.setItemLabelGenerator(room -> "Room " + room.getRoomId() +
                " (" + room.getRoomType() + ", " + room.getPrice() + ")");

        Checkbox paidField = new Checkbox("Paid");

        DateTimePicker reservedDateField = new DateTimePicker("Reserved Date");
        DateTimePicker checkInField = new DateTimePicker("Check-in Date");
        DateTimePicker checkOutField = new DateTimePicker("Check-out Date");


        FormLayout form = new FormLayout(
                userField,
                roomField,
                reservedDateField,
                checkInField,
                checkOutField,
                paidField
        );

        form.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("500px", 2),
                new FormLayout.ResponsiveStep("800px", 3)
        );


        Button addButton = new Button("Add", e -> {
            if (userField.isEmpty() || roomField.isEmpty()) {
                Notification.show("User and Room are required", 3000, Notification.Position.MIDDLE);
                return;
            }

            GuestRoom reservation = new GuestRoom();
            reservation.setReservationCodeId(reservationService.generateReservationCode());
            reservation.setGuest(userField.getValue());
            reservation.setRoom(roomField.getValue());

            reservation.setPaid(paidField.getValue());

            // --- optional fields ---
            if (reservedDateField.getValue() != null) {
                reservation.setReservedDate(reservedDateField.getValue());
            }
            if (checkInField.getValue() != null) {
                reservation.setCheckIn(true);
                reservation.setCheckInDate(checkInField.getValue());
            }
            if (checkOutField.getValue() != null) {
                reservation.setCheckOut(true);
                reservation.setCheckOutDate(checkOutField.getValue());
            }

            reservationService.addReservation(reservation);
            updateReservations(reservationService, roomService, userService);
            dialog.close();
        });

        dialog.add(form, addButton);
        dialog.open();
    }

    private void openReservationEditDialog(GuestRoom reservation,
                                           GuestRoomService reservationService,
                                           RoomService roomService,
                                           UserService userService) {

        Dialog dialog = new Dialog();
        dialog.setWidth("800px");
        dialog.setHeaderTitle("Edit reservation " + reservation.getReservationCodeId());

        ComboBox<HotelUser> userField = new ComboBox<>("User");
        userField.setItems(userService.getAllGuests());
        userField.setValue(reservation.getGuest());
        userField.setItemLabelGenerator(HotelUser::getLogin);

        ComboBox<Room> roomField = new ComboBox<>("Room");
        roomField.setItems(
                roomService.getAllAvailableRooms()
        );

        //dodaje aktualny pokoj rezerwacji, nawet jak moze bedzie edytowalna rezerwacja
        if (!roomField.getListDataView().contains(reservation.getRoom())) {
            roomField.getListDataView().addItem(reservation.getRoom());
        }

        roomField.setValue(reservation.getRoom());
        roomField.setItemLabelGenerator(room -> "Room " + room.getRoomId());

        DateTimePicker reservedDateField = new DateTimePicker("Reserved Date");
        reservedDateField.setValue(reservation.getReservedDate());

        DateTimePicker checkInField = new DateTimePicker("Check-in");
        checkInField.setValue(reservation.getCheckInDate());

        DateTimePicker checkOutField = new DateTimePicker("Check-out");
        checkOutField.setValue(reservation.getCheckOutDate());

        Checkbox paidField = new Checkbox("Paid");
        paidField.setValue(reservation.isPaid());

        FormLayout form = new FormLayout(
                userField,
                roomField,
                reservedDateField,
                checkInField,
                checkOutField,
                paidField
        );

        form.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("500px", 2),
                new FormLayout.ResponsiveStep("800px", 3)
        );

        Button saveButton = new Button("Save", e -> {

            reservation.setGuest(userField.getValue());
            reservation.setRoom(roomField.getValue());
            reservation.setPaid(paidField.getValue());

            reservation.setReservedDate(reservedDateField.getValue());
            reservation.setCheckInDate(checkInField.getValue());
            reservation.setCheckOutDate(checkOutField.getValue());

            reservation.setCheckIn(checkInField.getValue() != null);
            reservation.setCheckOut(checkOutField.getValue() != null);

            reservationService.addReservation(reservation);
            updateReservations(reservationService, roomService, userService);
            dialog.close();
        });

        dialog.add(form, saveButton);
        dialog.open();
    }


    private void updateReservations(GuestRoomService reservationService, RoomService roomService, UserService userService) {
        this.allReservations = reservationService.getAllReservations();
        updateReservationsLayout(allReservations, reservationService, roomService, userService);
    }

    private void updateReservationsLayout(List<GuestRoom> reservations,  GuestRoomService reservationService, RoomService roomService, UserService userService) {
        reservationLayout.removeAll();
        reservations.forEach(reservation ->
                reservationLayout.add(
                        reservationCard(reservation, reservationService, roomService, userService
                        )
                )
        );
    }
    private Component reservationCard(GuestRoom reservation, GuestRoomService reservationService, RoomService roomService, UserService userService) {
        Div card = new Div();
        card.addClassName("card");

        H3 title = new H3("Reservation " + reservation.getReservationCodeId());
        Paragraph userLogin = new Paragraph("User login: " + reservation.getGuest().getLogin());
        Paragraph roomId = new Paragraph("Room id: " + reservation.getRoom().getRoomId());
        Paragraph reservedDate = new Paragraph("Reserved date: " + reservation.getReservedDate());
        Paragraph checkInDate = new Paragraph("Check in date: " + reservation.getCheckInDate());
        Paragraph checkOutDate = new Paragraph("Check out date: " + reservation.getCheckOutDate());

        Button edit = new Button("Edit", e -> openReservationEditDialog(reservation, reservationService, roomService, userService));
        Button delete = getDeleteButton(reservation, reservationService, roomService, userService);

        HorizontalLayout actions = new HorizontalLayout(edit, delete);

        card.add(title, userLogin, roomId, reservedDate, checkInDate, checkOutDate, actions);
        return card;
    }

    private Button getDeleteButton(GuestRoom reservation, GuestRoomService reservationService, RoomService roomService, UserService userService) {
        Button delete = new Button("Delete", e -> {
            ConfirmDialog dialog = new ConfirmDialog();
            dialog.setHeader("Delete reservation " + reservation.getReservationCodeId());
            dialog.setText("Are you sure you want to delete this reservation?");

            dialog.setCancelable(true);
            dialog.setCancelText("Cancel");

            dialog.setConfirmText("Delete");
            dialog.setConfirmButtonTheme("error primary");

            dialog.addConfirmListener(event -> {
                reservationService.deleteReservationById(reservation.getGuestRoomId());
                updateReservations(reservationService, roomService, userService);
            });

            dialog.open();
        });
        return delete;
    }
}