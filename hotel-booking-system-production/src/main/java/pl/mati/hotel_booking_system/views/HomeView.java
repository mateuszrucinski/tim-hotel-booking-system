package pl.mati.hotel_booking_system.views;

import com.vaadin.flow.component.Component;
import com.vaadin.flow.component.UI;
import com.vaadin.flow.component.avatar.Avatar;
import com.vaadin.flow.component.avatar.AvatarVariant;
import com.vaadin.flow.component.button.Button;
import com.vaadin.flow.component.combobox.ComboBox;
import com.vaadin.flow.component.contextmenu.ContextMenu;
import com.vaadin.flow.component.formlayout.FormLayout;
import com.vaadin.flow.component.html.*;
import com.vaadin.flow.component.orderedlayout.FlexComponent;
import com.vaadin.flow.component.orderedlayout.HorizontalLayout;
import com.vaadin.flow.component.orderedlayout.VerticalLayout;
import com.vaadin.flow.component.textfield.NumberField;
import com.vaadin.flow.router.Route;
import jakarta.annotation.security.RolesAllowed;
import org.springframework.security.core.context.SecurityContextHolder;
import pl.mati.hotel_booking_system.entity.GuestRoom;
import pl.mati.hotel_booking_system.entity.HotelUser;
import pl.mati.hotel_booking_system.entity.Room;
import pl.mati.hotel_booking_system.security.UserDetailsImpl;
import pl.mati.hotel_booking_system.service.GuestRoomService;
import pl.mati.hotel_booking_system.service.RoomService;
import pl.mati.hotel_booking_system.util.RoomType;

import java.util.List;

@Route("home")
@RolesAllowed("GUEST")
public class HomeView extends VerticalLayout {

    private final Div cardsLayout = new Div();

    public HomeView(RoomService roomService, GuestRoomService guestRoomService) {
        setSizeFull();

        //top bar
        HorizontalLayout topBar = new HorizontalLayout();
        topBar.addClassName("top-bar");
        topBar.setWidthFull();
        topBar.setPadding(true);
        topBar.setJustifyContentMode(FlexComponent.JustifyContentMode.BETWEEN);
        topBar.setAlignItems(Alignment.CENTER);
        topBar.setWrap(true);

        H1 title = new H1("Hotelling");
        Avatar avatar = getAvatar();

        topBar.add(title, avatar);
        add(topBar);

        //reserved rooms list from user
        HotelUser currentUser = ((UserDetailsImpl) SecurityContextHolder.getContext()
                .getAuthentication().getPrincipal()).getHotelUser();

        List<GuestRoom> userReservations = guestRoomService.getReservationsByUserWhereIsNotCheckOut(currentUser);
        if(!userReservations.isEmpty()) {
            Component reservationTitle = centerTitle("My reservation");
            add(reservationTitle);
            //kafelki reservations
            Div reservationCardsLayout = new Div();
            reservationCardsLayout.addClassName("cards");
            reservationCardsLayout.setWidthFull();
            reservationCardsLayout.removeAll();
            userReservations.forEach(reservedRoom -> reservationCardsLayout.add(reservationCardComponent(reservedRoom)));
            add(reservationCardsLayout);
        }

        //tytul
        add(centerTitle("Available rooms"));

        // Filter bar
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
            updateCards(filteredRooms);
        });

        FormLayout filterBar = new FormLayout(typeFilter, minPrice, maxPrice, filterButton);
        filterBar.addClassName("filter-bar");
        filterBar.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("600px", 2),
                new FormLayout.ResponsiveStep("900px", 4)
        );
        add(filterBar);

        // room grid
        //dodanie swojego diva
        cardsLayout.addClassName("cards");
        cardsLayout.setWidthFull();
        roomService.getAllAvailableRooms();
        updateCards(roomService.getAllAvailableRooms());
        add(cardsLayout);
    }

    public static Avatar getAvatar() {
        Avatar avatar = new Avatar();
        avatar.addThemeVariants(AvatarVariant.LUMO_LARGE);

        // menu pod avatarem
        ContextMenu avatarMenu = new ContextMenu(avatar);
        //otworz nie jak hover tylko jak klikniesz
        avatarMenu.setOpenOnClick(true);

        avatarMenu.addItem("Log out", e -> {
            UI.getCurrent().getPage().setLocation("logout");
        });
        return avatar;
    }

    private Component centerTitle(String textTitle) {
        Div titleDiv = new Div();
        titleDiv.addClassName("center-title");
        titleDiv.setWidthFull();
        titleDiv.add(new H2(textTitle));
        return titleDiv;
    }

    private Component reservationCardComponent(GuestRoom reservedRoom) {
        Div card = new Div();
        card.setWidthFull();
        card.addClassName("card");

        H3 title = new H3("Reserved Room " + reservedRoom.getRoom().getRoomId());
        Paragraph type = new Paragraph("Type: " + reservedRoom.getRoom().getRoomType());
        Paragraph state = new Paragraph("State: " + reservedRoom.getRoom().getState());
        Paragraph reservationCode = new Paragraph("Reservation Code: " + reservedRoom.getReservationCodeId());

        Button details = new Button("Details", e ->
                UI.getCurrent().navigate("home/reservation/room/" + reservedRoom.getRoom().getRoomId())
        );
        details.addThemeName("big-round");

        card.add(title, type, state, reservationCode, details);
        return card;
    }

    private Component roomCardComponent(Room room) {
        Div card = new Div();
        card.setWidthFull();
        card.addClassName("card");

        H3 title = new H3("Room " + room.getRoomId());
        Paragraph type = new Paragraph("Type: " + room.getRoomType());
        Paragraph price = new Paragraph("Price: " + room.getPrice());
        Paragraph state = new Paragraph("State: " + room.getState());

        Button details = new Button("Details", e ->
                UI.getCurrent().navigate("home/room/" + room.getRoomId())
        );
        details.addThemeName("big-round");

        card.add(title, type, price, state, details);
        return card;
    }

    private void updateCards(List<Room> rooms) {
        cardsLayout.removeAll();
        rooms.forEach(room -> cardsLayout.add(roomCardComponent(room)));
    }
}

