package pl.mati.hotel_booking_system.views;

import com.vaadin.flow.component.AttachEvent;
import com.vaadin.flow.component.html.Span;
import com.vaadin.flow.component.orderedlayout.VerticalLayout;
import com.vaadin.flow.router.Route;
import com.vaadin.flow.server.VaadinSession;
import jakarta.annotation.security.PermitAll;
import org.springframework.security.core.context.SecurityContextHolder;

@Route("logout")
@PermitAll
public class LogoutView extends VerticalLayout {

    public LogoutView() {
        add(new Span("Logging out..."));
        setSizeFull();
        setAlignItems(Alignment.CENTER);
        setJustifyContentMode(JustifyContentMode.CENTER);
    }

    @Override
    protected void onAttach(AttachEvent attachEvent) {
        SecurityContextHolder.clearContext();
        //zabij http session
        VaadinSession.getCurrent().getSession().invalidate();
        attachEvent.getUI().navigate("login");
    }
}