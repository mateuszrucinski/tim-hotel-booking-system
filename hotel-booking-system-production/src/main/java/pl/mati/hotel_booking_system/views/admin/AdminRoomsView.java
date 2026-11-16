package pl.mati.hotel_booking_system.views.admin;

import com.vaadin.flow.component.Component;
import com.vaadin.flow.component.button.Button;
import com.vaadin.flow.component.combobox.ComboBox;
import com.vaadin.flow.component.confirmdialog.ConfirmDialog;
import com.vaadin.flow.component.dialog.Dialog;
import com.vaadin.flow.component.formlayout.FormLayout;
import com.vaadin.flow.component.grid.Grid;
import com.vaadin.flow.component.html.Div;
import com.vaadin.flow.component.html.H2;
import com.vaadin.flow.component.html.H3;
import com.vaadin.flow.component.html.Paragraph;
import com.vaadin.flow.component.orderedlayout.HorizontalLayout;
import com.vaadin.flow.component.orderedlayout.VerticalLayout;
import com.vaadin.flow.component.textfield.NumberField;
import com.vaadin.flow.component.textfield.TextField;
import com.vaadin.flow.router.Route;
import jakarta.annotation.security.RolesAllowed;
import pl.mati.hotel_booking_system.entity.Room;
import pl.mati.hotel_booking_system.service.RoomService;
import pl.mati.hotel_booking_system.util.RoomState;
import pl.mati.hotel_booking_system.util.RoomType;
import pl.mati.hotel_booking_system.util.UserRole;

import java.util.List;

@Route("admin/rooms")
@RolesAllowed("ADMIN")
public class AdminRoomsView extends VerticalLayout {

    private final Div roomsLayout = new Div();

    public AdminRoomsView(RoomService roomService) {
        setSizeFull();
        setHeightFull();

        add(buildTopBar());

        Button addRoomButton = new Button("Add New Room", e -> openRoomAddDialog(roomService));

        //filterbar
        add(buildFilterBar(roomService));

        //flexbox
        roomsLayout.addClassName("cards");
        roomsLayout.setWidthFull();
        H2 title = new H2("Rooms");
        updateRooms(roomService.getAllRooms(), roomService);

        add(title, addRoomButton, roomsLayout);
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

    private Component buildFilterBar(RoomService roomService) {
        ComboBox<RoomType> typeFilter = new ComboBox<>("Room type");
        typeFilter.setItems(RoomType.values());
        typeFilter.setClearButtonVisible(true);

        NumberField minPrice = new NumberField("Price from");
        minPrice.setStep(1);
        minPrice.setMin(0);

        NumberField maxPrice = new NumberField("Price to");
        maxPrice.setStep(1);
        maxPrice.setMin(0);

        Button filterButton = new Button("Filter");
        filterButton.addClassName("big-round");
        filterButton.addClickListener(e -> {
            RoomType selectedType = typeFilter.getValue();
            int min = minPrice.getValue() != null ? minPrice.getValue().intValue() : 0;
            int max = maxPrice.getValue() != null ? maxPrice.getValue().intValue() : 0;

            List<Room> filteredRooms = roomService.getFilteredRooms(selectedType, min, max);
            updateRooms(filteredRooms, roomService);
        });

        FormLayout filterBar = new FormLayout(typeFilter, minPrice, maxPrice, filterButton);
        filterBar.addClassName("filter-bar");
        filterBar.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("600px", 2),
                new FormLayout.ResponsiveStep("900px", 4)
        );
        return filterBar;
    }

    private void openRoomEditDialog(Room room, RoomService roomService) {
        Dialog dialog = new Dialog();
        dialog.setHeaderTitle("Edit room " + room.getRoomId());

        TextField priceField = new TextField("Price");
        priceField.setValue(String.valueOf(room.getPrice()));

        ComboBox<RoomType> typeField = new ComboBox<>("Type", RoomType.values());
        typeField.setValue(room.getRoomType());

        ComboBox<RoomState> stateField = new ComboBox<>("State", RoomState.values());
        stateField.setValue(room.getState());

        FormLayout form = new FormLayout(priceField, typeField, stateField);
        form.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("600px", 3)
        );

        Button saveButton = new Button("Save", e -> {
            room.setPrice(Float.parseFloat(priceField.getValue()));
            room.setRoomType(typeField.getValue());
            room.setState(stateField.getValue());
            roomService.addRoom(room);
            updateRooms(roomService.getAllRooms(), roomService);
            dialog.close();
        });

        dialog.add(form, saveButton);
        dialog.open();
    }

    private void openRoomAddDialog(RoomService roomService) {
        Dialog dialog = new Dialog();
        dialog.setWidth("800px");

        dialog.setHeaderTitle("Add new room");

        TextField priceField = new TextField("Price");
        ComboBox<RoomType> typeField = new ComboBox<>("Type", RoomType.values());
        typeField.setItems(RoomType.values());

        ComboBox<RoomState> stateField = new ComboBox<>("State", RoomState.values());
        stateField.setItems(RoomState.values());

        FormLayout form = new FormLayout(priceField, typeField, stateField);
        form.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("400px", 2),
                new FormLayout.ResponsiveStep("600px", 3)
        );

        Button addButton = new Button("Add", e -> {
            Room newRoom = new Room();
            newRoom.setPrice(Float.parseFloat(priceField.getValue()));
            newRoom.setRoomType(typeField.getValue());
            newRoom.setState(stateField.getValue());
            roomService.addRoom(newRoom);
            updateRooms(roomService.getAllRooms(), roomService);
            dialog.close();
        });

        dialog.add(form, addButton);
        dialog.open();
    }
    private Component roomCard(Room room, RoomService roomService) {
        Div card = new Div();
        card.addClassName("card");

        H3 title = new H3("Room " + room.getRoomId());
        Paragraph type = new Paragraph("Type: " + room.getRoomType());
        Paragraph price = new Paragraph("Price: " + room.getPrice());
        Paragraph state = new Paragraph("State: " + room.getState());

        Button edit = new Button("Edit", e -> openRoomEditDialog(room, roomService));
        Button delete = getDeleteButton(room, roomService);

        HorizontalLayout actions = new HorizontalLayout(edit, delete);

        card.add(title, type, price, state, actions);
        return card;
    }

    private Button getDeleteButton(Room room, RoomService roomService) {
        Button delete = new Button("Delete", e -> {
            ConfirmDialog dialog = new ConfirmDialog();
            dialog.setHeader("Delete Room " + room.getRoomId());
            dialog.setText("Are you sure you want to delete this room?");

            dialog.setCancelable(true);
            dialog.setCancelText("Cancel");

            dialog.setConfirmText("Delete");
            dialog.setConfirmButtonTheme("error primary");

            dialog.addConfirmListener(event -> {
                roomService.deleteRoom(room.getRoomId());
                updateRooms(roomService.getAllRooms(), roomService);
            });

            dialog.open();
        });
        return delete;
    }

    private void updateRooms(List<Room> rooms, RoomService roomService) {
        roomsLayout.removeAll();
        rooms.forEach(room -> roomsLayout.add(roomCard(room, roomService)));
    }
}
