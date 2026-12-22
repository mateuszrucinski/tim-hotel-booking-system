import 'package:material_ui/material_ui.dart';

import '../../data/hotel_api.dart';
import '../../data/realtime/hotel_event.dart';
import '../../data/reservations_repository.dart';
import '../auth/account.dart';
import '../currency/price_format.dart';
import '../live_state.dart';
import '../load_error.dart';
import '../rooms/catalog.dart';
import 'reservation_filters.dart';

class AdminReservations extends StatefulWidget {
  const AdminReservations({
    super.key,
    required this.repository,
    this.updates,
    this.initialGuest,
    this.prices = const PriceFormat.pln(),
  });

  final ReservationsRepository repository;
  final Stream<HotelEvent>? updates;
  final Account? initialGuest;
  final PriceFormat prices;

  @override
  State<AdminReservations> createState() => _AdminReservationsState();
}

class _AdminReservationsState extends LiveState<AdminReservations> {
  late final search = TextEditingController(text: guestLabel);
  String? get guestLabel {
    final guest = widget.initialGuest;
    if (guest == null) return null;
    return guest.email.isEmpty ? guest.name : guest.email;
  }

  ReservationStatus? status;
  DateTimeRange? dates;
  List<Reservation> bookings = const [];
  HotelException? error;
  bool busy = false;
  bool reloadPending = false;

  @override
  Stream<HotelEvent>? get updates => widget.updates;

  @override
  void onHotelEvent(HotelEvent event) {
    if (!event.affectsReservations) return;
    if (busy) {
      reloadPending = true;
    } else {
      load();
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    reloadPending = false;
    setState(() {
      error = null;
      busy = true;
    });
    try {
      final result = await widget.repository.bookings();
      if (mounted) setState(() => bookings = result);
    } on HotelException catch (e) {
      if (!mounted) return;
      setState(() {
        bookings = const [];
        error = e;
      });
    } finally {
      if (mounted) setState(() => busy = false);
      if (mounted && reloadPending) load();
    }
  }

  Future<void> change(Reservation booking, BookingAction action) async {
    if (busy) return;
    setState(() => busy = true);
    String message;
    try {
      await widget.repository.change(booking, action);
      message = switch (action) {
        BookingAction.cancel => 'Anulowano rezerwację ${booking.code}.',
        BookingAction.checkIn =>
          'Zameldowano gościa w pokoju ${booking.room.number}.',
        BookingAction.checkOut =>
          'Wymeldowano gościa z pokoju ${booking.room.number}.',
      };
    } on HotelException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    await load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void clearFilters() {
    search.clear();
    setState(() {
      dates = null;
      status = null;
    });
  }

  Future<void> pickDates() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: dates,
      helpText: 'Dni pobytu',
      saveText: 'Wybierz',
      confirmText: 'Wybierz',
    );
    if (mounted && range != null) setState(() => dates = range);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final green = theme.colorScheme.primary;
    final format = MaterialLocalizations.of(context).formatCompactDate;
    final today = DateUtils.dateOnly(DateTime.now());
    final range = dates;
    final guest = search.text == guestLabel ? widget.initialGuest : null;
    final results = filterReservations(
      bookings,
      today: today,
      // E-mail zapisany przy rezerwacji może różnić się od bieżącego.
      query: guest == null ? search.text : '',
      guestId: guest?.id,
      guestEmail: guest?.id == null ? guest?.email : null,
      status: status,
      // W kalendarzu oba dni są wliczone, a w Stay koniec to dzień wyjazdu.
      dates: range == null
          ? null
          : Stay(range.start, DateUtils.addDaysToDate(range.end, 1)),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              'HOTEL PANORAMA   /   ADMINISTRACJA',
              style: TextStyle(
                color: green,
                fontSize: 11,
                letterSpacing: 1.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  error != null || (busy && bookings.isEmpty)
                      ? 'Rezerwacje'
                      : 'Rezerwacje · ${results.length}',
                  style: TextStyle(
                    fontFamily: 'serif',
                    color: green,
                    fontSize: 32,
                  ),
                ),
                IconButton(
                  tooltip: 'Odśwież rezerwacje',
                  icon: const Icon(Icons.refresh),
                  onPressed: busy ? null : load,
                ),
              ],
            ),
            const SizedBox(height: 22),
            TextField(
              controller: search,
              decoration: const InputDecoration(
                labelText: 'Gość, kod lub numer pokoju',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final fieldWidth = width >= 600 ? (width - 16) / 2 : width;
                return Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: fieldWidth,
                      child: DropdownButtonFormField<ReservationStatus>(
                        key: ValueKey(status),
                        initialValue: status,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Status rezerwacji',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem(child: Text('Wszystkie')),
                          for (final option in ReservationStatus.values)
                            DropdownMenuItem(
                              value: option,
                              child: Text(option.label),
                            ),
                        ],
                        onChanged: (v) => setState(() => status = v),
                      ),
                    ),
                    SizedBox(
                      width: fieldWidth,
                      child: OutlinedButton.icon(
                        onPressed: pickDates,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.date_range_outlined),
                        label: Text(
                          range == null
                              ? 'Dni pobytu'
                              : '${format(range.start)} – ${format(range.end)}',
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: clearFilters,
                child: const Text('Wyczyść filtry'),
              ),
            ),
            SizedBox(
              height: 4,
              child: busy ? const LinearProgressIndicator() : null,
            ),
            if (error != null)
              LoadError(error!, load)
            else if (!busy && results.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  bookings.isEmpty
                      ? 'Brak rezerwacji.'
                      : 'Brak rezerwacji spełniających kryteria.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final booking in results)
              _ReservationCard(
                key: ValueKey(booking.code),
                booking: booking,
                prices: widget.prices,
                status: ReservationStatus.of(booking, today),
                today: today,
                onChange: busy ? null : change,
              ),
          ],
        ),
      ),
    );
  }
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    super.key,
    required this.booking,
    required this.prices,
    required this.status,
    required this.today,
    required this.onChange,
  });

  final Reservation booking;
  final PriceFormat prices;
  final ReservationStatus status;

  final DateTime today;
  final void Function(Reservation, BookingAction)? onChange;

  Future<void> confirm(
    BuildContext context,
    String dates,
    BookingAction action,
  ) async {
    final (title, button) = switch (action) {
      BookingAction.cancel => (
        'Anulować rezerwację ${booking.code}?',
        'Tak, anuluj',
      ),
      BookingAction.checkIn => ('Zameldować gościa?', 'Tak, zamelduj'),
      BookingAction.checkOut => ('Wymeldować gościa?', 'Tak, wymelduj'),
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(
          [
            if (action != BookingAction.cancel) booking.code,
            if (booking.guestName != null && booking.guestName != booking.owner)
              booking.guestName!,
            if (booking.owner.isNotEmpty) booking.owner,
            'Pokój ${booking.room.number} · $dates',
            if (action == BookingAction.cancel)
              '\nPokój będzie znów dostępny w tym terminie.',
          ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Wróć'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(button),
          ),
        ],
      ),
    );
    if (context.mounted && confirmed == true) onChange?.call(booking, action);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final format = MaterialLocalizations.of(context).formatCompactDate;
    final room = booking.room;
    final stay = booking.stay;
    final dates = '${format(stay.start)} – ${format(stay.end)}';
    final statusColor = switch (status) {
      ReservationStatus.current ||
      ReservationStatus.checkedIn => colors.primary,
      ReservationStatus.upcoming => colors.tertiary,
      ReservationStatus.completed ||
      ReservationStatus.checkedOut => colors.onSurfaceVariant,
      ReservationStatus.cancelled => colors.error,
    };
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xffdedfd9)),
      ),
      child: ExpansionTile(
        shape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Flexible(
              child: Text(
                'Pokój ${room.number}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  status.label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: statusColor,
                  ),
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text(booking.code, style: theme.textTheme.titleSmall),
                  if (booking.guestName != null &&
                      booking.guestName != booking.owner)
                    Text(booking.guestName!),
                  if (booking.owner.isNotEmpty) Text(booking.owner),
                ],
              ),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text(dates),
                  Text(
                    prices.format(booking.totalPrice),
                    style: theme.textTheme.titleSmall,
                  ),
                ],
              ),
            ],
          ),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          const Divider(),
          Text(room.type.label, style: theme.textTheme.titleMedium),
          if (room.description.isNotEmpty) Text(room.description),
          const SizedBox(height: 8),
          Text(
            'Liczba nocy: ${stay.nights} · ${prices.format(room.price)} / noc',
          ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              for (final action in BookingAction.values)
                if (booking.allows(action, today))
                  TextButton(
                    onPressed: onChange == null
                        ? null
                        : () => confirm(context, dates, action),
                    style: action == BookingAction.cancel
                        ? TextButton.styleFrom(foregroundColor: colors.error)
                        : null,
                    child: Text(switch (action) {
                      BookingAction.cancel => 'Anuluj rezerwację',
                      BookingAction.checkIn => 'Zamelduj gościa',
                      BookingAction.checkOut => 'Wymelduj gościa',
                    }),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
