import 'package:material_ui/material_ui.dart';

import 'features/admin/reservations.dart';
import 'features/admin/rooms.dart';
import 'features/admin/users.dart';
import 'features/auth/account.dart';
import 'features/reservations/my_reservations.dart';
import 'features/rooms/catalog.dart';
import 'features/rooms/search.dart';

class Dashboard extends StatefulWidget {
  final RoomCatalog catalog;
  Dashboard(this.account, this.catalog, {super.key, DemoAuth? auth})
    : auth = auth ?? DemoAuth();
  final DemoAuth auth;
  final DemoAccount account;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int index = 0;
  DemoAccount? selectedGuest;

  void select(int value, {DemoAccount? guest}) => setState(() {
    index = value;
    selectedGuest = guest;
  });

  void cancelReservation(Reservation booking) {
    final today = DateUtils.dateOnly(DateTime.now());
    final account = widget.account;
    final changed = account.role == Role.admin
        ? widget.catalog.cancelAsAdmin(account, booking, today)
        : widget.catalog.cancel(account.email, booking, today);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          changed ? 'Rezerwacja anulowana.' : 'Nie można anulować rezerwacji.',
        ),
      ),
    );
  }

  Widget adminSection() => switch (index) {
    0 => AdminRooms(catalog: widget.catalog),
    1 => AdminReservations(
      bookings: widget.catalog.forAdmin(widget.account),
      onCancel: cancelReservation,
      initialGuest: selectedGuest?.email,
    ),
    _ => AdminUsers(
      searchUsers: (query, role) =>
          widget.auth.searchUsers(widget.account, query: query, role: role),
      onShowReservations: (guest) => select(1, guest: guest),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final sections = widget.account.role.sections;
    const icons = [
      Icons.bed_outlined,
      Icons.event_outlined,
      Icons.people_outline,
    ];
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.account.name),
        actions: [
          IconButton(
            tooltip: 'Wyloguj',
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              selectedIndex: index,
              onDestinationSelected: select,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (var i = 0; i < sections.length; i++)
                  NavigationRailDestination(
                    icon: Icon(icons[i]),
                    label: Text(sections[i]),
                  ),
              ],
            ),
          Expanded(
            child: widget.account.role == Role.guest
                ? IndexedStack(
                    index: index,
                    children: [
                      RoomSearch(
                        catalog: widget.catalog,
                        onBook: (room, stay) async {
                          final confirmed = await confirmBooking(
                            context,
                            room,
                            stay,
                          );
                          if (!mounted || !confirmed) return;
                          final booking = widget.catalog.reserve(
                            widget.account.email,
                            room,
                            stay,
                          );
                          setState(() {
                            if (booking != null) index = 1;
                          });
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                booking == null
                                    ? 'Termin jest już zajęty.'
                                    : 'Rezerwacja potwierdzona · ${booking.code}',
                              ),
                            ),
                          );
                        },
                      ),
                      MyReservations(
                        bookings: widget.catalog.forGuest(widget.account.email),
                        onSearch: () => select(0),
                        onCancel: cancelReservation,
                      ),
                    ],
                  )
                : adminSection(),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: select,
              destinations: [
                for (var i = 0; i < sections.length; i++)
                  NavigationDestination(
                    icon: Icon(icons[i]),
                    label: sections[i],
                  ),
              ],
            ),
    );
  }
}
