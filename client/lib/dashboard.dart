import 'package:material_ui/material_ui.dart';

import 'data/admin_rooms_repository.dart';
import 'data/admin_users_repository.dart';
import 'data/guest_repository.dart';
import 'data/hotel_api.dart';
import 'data/local/saved_searches.dart';
import 'data/nbp_exchange_rates.dart';
import 'data/realtime/hotel_event.dart';
import 'data/reservations_repository.dart';
import 'features/admin/reservations.dart';
import 'features/admin/rooms.dart';
import 'features/admin/users.dart';
import 'features/auth/account.dart';
import 'features/currency/currency_menu.dart';
import 'features/currency/price_format.dart';
import 'features/live_state.dart';
import 'features/load_error.dart';
import 'features/reservations/my_reservations.dart';
import 'features/rooms/catalog.dart';
import 'features/rooms/search.dart';

class Dashboard extends StatefulWidget {
  final RoomCatalog catalog;
  Dashboard(
    this.account,
    this.catalog, {
    super.key,
    DemoAuth? auth,
    this.guest,
    this.updates,
    this.adminRooms,
    this.adminReservations,
    this.adminUsers,
    this.exchangeRates,
  }) : auth = auth ?? DemoAuth();
  final DemoAuth auth;
  final GuestRepository? guest;
  final Stream<HotelEvent>? updates;
  final AdminRoomsRepository? adminRooms;
  final ReservationsRepository? adminReservations;
  final AdminUsersRepository? adminUsers;
  final NbpExchangeRates? exchangeRates;
  final Account account;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends LiveState<Dashboard> {
  int index = 0;
  Account? selectedGuest;
  late final rates = widget.exchangeRates ?? NbpExchangeRates();
  PriceFormat prices = const PriceFormat.pln();

  late final guest =
      widget.guest ?? DemoGuestRepository(widget.catalog, widget.account.email);
  late final savedSearches = SqliteSavedSearches(widget.account);
  late final adminRooms =
      widget.adminRooms ?? DemoAdminRoomsRepository(widget.catalog);
  late final adminReservations =
      widget.adminReservations ??
      DemoAdminReservationsRepository(widget.catalog, widget.account);
  late final adminUsers =
      widget.adminUsers ??
      DemoAdminUsersRepository(widget.auth, widget.account);
  Future<List<Reservation>>? bookings;
  int searchVersion = 0;
  bool saving = false;
  LiveDisconnected? interruption;

  @override
  Stream<HotelEvent>? get updates => widget.updates;

  @override
  void onHotelEvent(HotelEvent event) {
    if (event is LiveDisconnected) {
      setState(() => interruption = event);
    } else if (event is LiveConnected) {
      setState(() => interruption = null);
    }
    if (widget.account.role == Role.guest &&
        index == 1 &&
        event.affectsReservations) {
      setState(() => bookings = null);
    }
  }

  void select(int value, {Account? guest}) => setState(() {
    index = value;
    selectedGuest = guest;
    if (widget.account.role == Role.guest) {
      if (value == 0) {
        searchVersion++;
      } else {
        bookings = null;
      }
    }
  });

  void message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> save(
    Future<Reservation> Function() operation, {
    BookingAction? action,
  }) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final booking = await operation();
      if (!mounted) return;
      select(1);
      message(switch (action) {
        null => 'Rezerwacja potwierdzona · ${booking.code}',
        BookingAction.cancel => 'Rezerwacja anulowana.',
        BookingAction.checkIn => 'Zameldowano w pokoju ${booking.room.number}.',
        BookingAction.checkOut =>
          'Wymeldowano z pokoju ${booking.room.number}.',
      });
    } on HotelException catch (error) {
      if (!mounted) return;
      select(index);
      message(error.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> book(Room room, Stay stay) async {
    final confirmed = await confirmBooking(context, room, stay, prices: prices);
    if (!mounted || !confirmed) return;
    await save(() => guest.reserve(room, stay));
  }

  Widget guestSection() => IndexedStack(
    index: index,
    children: [
      RoomSearch(
        repository: guest,
        updates: index == 0 ? updates : null,
        priceFormat: prices,
        savedSearches: savedSearches,
        version: searchVersion,
        onBook: saving ? null : book,
      ),
      if (index == 1)
        FutureBuilder<List<Reservation>>(
          future: bookings ??= guest.bookings(),
          builder: (context, snapshot) {
            if (!snapshot.hasData &&
                snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: LoadError(snapshot.error!, () => select(1)));
            }
            return MyReservations(
              bookings: snapshot.requireData,
              prices: prices,
              onSearch: () => select(0),
              onChange: saving
                  ? null
                  : (booking, action) => save(
                      () => guest.change(booking, action),
                      action: action,
                    ),
            );
          },
        ),
    ],
  );

  Widget adminSection() => switch (index) {
    0 => AdminRooms(repository: adminRooms, prices: prices, updates: updates),
    1 => AdminReservations(
      repository: adminReservations,
      updates: updates,
      prices: prices,
      initialGuest: selectedGuest,
    ),
    _ => AdminUsers(
      repository: adminUsers,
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
        bottom: interruption == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(28),
                child: Container(
                  height: 28,
                  alignment: Alignment.center,
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      interruption!.retrying
                          ? 'Aktualizacje na żywo przerwane. Łączę ponownie…'
                          : 'Aktualizacje na żywo niedostępne.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ),
        titleSpacing: wide ? null : 8,
        title: Text(
          widget.account.name,
          style: wide ? null : Theme.of(context).textTheme.titleMedium,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          CurrencyMenu(
            prices: prices,
            rates: rates,
            onChanged: (value) => setState(() => prices = value),
          ),
          if (widget.account.role == Role.guest)
            IconButton(
              tooltip: 'Odśwież',
              icon: const Icon(Icons.refresh),
              onPressed: saving ? null : () => select(index),
            ),
          IconButton(
            tooltip: 'Wyloguj',
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: Stack(
        children: [
          Row(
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
                    ? guestSection()
                    : adminSection(),
              ),
            ],
          ),
          if (saving) const LinearProgressIndicator(),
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
