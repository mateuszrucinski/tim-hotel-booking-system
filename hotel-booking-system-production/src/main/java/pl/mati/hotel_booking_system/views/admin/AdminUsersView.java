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
import com.vaadin.flow.component.textfield.TextField;
import com.vaadin.flow.router.Route;
import jakarta.annotation.security.RolesAllowed;
import pl.mati.hotel_booking_system.entity.HotelUser;
import pl.mati.hotel_booking_system.repository.UserRepository;
import pl.mati.hotel_booking_system.service.UserService;
import pl.mati.hotel_booking_system.util.UserRole;

import java.util.List;

@Route("admin/users")
@RolesAllowed("ADMIN")
public class AdminUsersView extends VerticalLayout {

    private final Div usersLayout = new Div();
    private List<HotelUser> allUsers;

    private final UserService userService;

    public AdminUsersView(UserService userService) {
        this.userService = userService;

        setSizeFull();
        setHeightFull();

        add(buildTopBar());

        add(new H2("Users"));

        add(buildFilterBar());

        // Users list
        usersLayout.addClassName("cards");
        usersLayout.setWidthFull();
        add(usersLayout);

        allUsers = userService.getAllUsers();
        updateUsersLayout(allUsers);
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

    private Component buildFilterBar() {
        TextField loginSearch = new TextField("Login contains");
        loginSearch.setClearButtonVisible(true);

        ComboBox<UserRole> roleFilter = new ComboBox<>("Role");
        roleFilter.setItems(UserRole.values());
        roleFilter.setClearButtonVisible(true);

        Button filterBtn = new Button("Filter", e -> filterUsers(loginSearch.getValue(), roleFilter.getValue()));
        filterBtn.addClassName("big-round");

        FormLayout form = new FormLayout(loginSearch, roleFilter, filterBtn);
        form.addClassName("filter-bar");
        form.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("600px", 2),
                new FormLayout.ResponsiveStep("900px", 3)
        );

        return form;
    }

    private void filterUsers(String login, UserRole role) {
        List<HotelUser> filtered = allUsers.stream()
                .filter(u -> login == null || login.isEmpty() || u.getLogin().toLowerCase().contains(login.toLowerCase()))
                .filter(u -> role == null || u.getUserRole() == role)
                .toList();

        updateUsersLayout(filtered);
    }

    private void updateUsers() {
        allUsers = userService.getAllUsers();
        updateUsersLayout(allUsers);
    }

    private void updateUsersLayout(List<HotelUser> users) {
        usersLayout.removeAll();
        users.forEach(user -> usersLayout.add(userCard(user)));
    }

    private Component userCard(HotelUser user) {
        Div card = new Div();
        card.addClassName("card");
        card.setWidthFull();

        H3 title = new H3("User: " + user.getLogin());
        Paragraph role = new Paragraph("Role: " + user.getUserRole());

        Button edit = new Button("Edit", e -> openEditDialog(user));
        Button delete = deleteButton(user);

        HorizontalLayout actions = new HorizontalLayout(edit, delete);

        card.add(title, role, actions);
        return card;
    }

    private Button deleteButton(HotelUser user) {
        return new Button("Delete", e -> {
            ConfirmDialog dialog = new ConfirmDialog();
            dialog.setHeader("Delete user " + user.getLogin());
            dialog.setText("Are you sure you want to delete this user?");
            dialog.setCancelable(true);
            dialog.setConfirmText("Delete");
            dialog.setConfirmButtonTheme("error primary");

            dialog.addConfirmListener(ev -> {
                userService.deleteUser(user.getUserId());
                updateUsers();
            });

            dialog.open();
        });
    }

    private void openEditDialog(HotelUser user) {
        Dialog dialog = new Dialog();
        dialog.setHeaderTitle("Edit user " + user.getLogin());
        dialog.setWidth("500px");

        TextField login = new TextField("Login");
        login.setValue(user.getLogin());

        ComboBox<UserRole> role = new ComboBox<>("Role", UserRole.values());
        role.setValue(user.getUserRole());

        FormLayout form = new FormLayout(login, role);
        form.setResponsiveSteps(
                new FormLayout.ResponsiveStep("0", 1),
                new FormLayout.ResponsiveStep("600px", 2)
        );

        Button save = new Button("Save", e -> {
            user.setLogin(login.getValue());
            user.setUserRole(role.getValue());
            userService.saveUser(user);
            updateUsers();
            dialog.close();
        });

        dialog.add(form, save);
        dialog.open();
    }
}