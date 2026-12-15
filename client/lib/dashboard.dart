import 'features/admin/rooms.dart';
import 'features/rooms/catalog.dart';
import 'features/reservations/my_reservations.dart';

import 'package:material_ui/material_ui.dart';

import 'features/rooms/search.dart';

import 'features/auth/account.dart';

class Dashboard extends StatefulWidget {
  final RoomCatalog catalog;
  const Dashboard(this.account, this.catalog, {super.key});
  final DemoAccount account;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final sections = widget.account.role.sections;
    const icons = [
      Icons.bed_outlined,
      Icons.event_outlined,
      Icons.people_outline,
    ];
    final wide = MediaQuery.sizeOf(context).width >= 800;
    void select(int value) => setState(() => index = value);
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
                        onCancel: (booking) {
                          final changed = widget.catalog.cancel(
                            widget.account.email,
                            booking,
                            DateUtils.dateOnly(DateTime.now()),
                          );
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                changed
                                    ? 'Rezerwacja anulowana.'
                                    : 'Nie można anulować rezerwacji.',
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  )
                : index == 0
                ? AdminRooms(catalog: widget.catalog)
                : Center(
                    child: Text(
                      '${sections[index]}\nSekcja w przygotowaniu',
                      textAlign: TextAlign.center,
                    ),
                  ),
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
