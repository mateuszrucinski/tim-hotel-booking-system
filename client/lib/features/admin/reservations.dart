import 'package:material_ui/material_ui.dart';

import '../rooms/catalog.dart';
import 'reservation_filters.dart';

class AdminReservations extends StatefulWidget {
  const AdminReservations({
    super.key,
    required this.bookings,
    required this.onCancel,
    this.initialGuest,
  });

  final List<Reservation> bookings;
  final String? initialGuest;
  final ValueChanged<Reservation> onCancel;

  @override
  State<AdminReservations> createState() => _AdminReservationsState();
}

class _AdminReservationsState extends State<AdminReservations> {
  late final search = TextEditingController(text: widget.initialGuest);
  ReservationStatus? status;
  DateTimeRange? dates;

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
    final results = filterReservations(
      widget.bookings,
      today: today,
      query: search.text,
      guestEmail: search.text == widget.initialGuest
          ? widget.initialGuest
          : null,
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
            Text(
              'Rezerwacje · ${results.length}',
              style: TextStyle(fontFamily: 'serif', color: green, fontSize: 32),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: search,
              decoration: const InputDecoration(
                labelText: 'E-mail gościa, kod lub numer pokoju',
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
            if (results.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  widget.bookings.isEmpty
                      ? 'Brak rezerwacji.'
                      : 'Brak rezerwacji spełniających kryteria.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final booking in results)
              _ReservationCard(
                key: ValueKey(booking.code),
                booking: booking,
                status: ReservationStatus.of(booking, today),
                onCancel: widget.onCancel,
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
    required this.status,
    required this.onCancel,
  });

  final Reservation booking;
  final ReservationStatus status;
  final ValueChanged<Reservation> onCancel;

  Future<void> confirmCancel(BuildContext context, String dates) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text('Anulować rezerwację ${booking.code}?'),
        content: Text(
          '${booking.owner}\nPokój ${booking.room.number} · $dates\n\n'
          'Pokój będzie znów dostępny w tym terminie.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Wróć'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Tak, anuluj'),
          ),
        ],
      ),
    );
    if (context.mounted && confirmed == true) onCancel(booking);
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
      ReservationStatus.current => colors.primary,
      ReservationStatus.upcoming => colors.tertiary,
      ReservationStatus.completed => colors.onSurfaceVariant,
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
                  Text(booking.owner),
                ],
              ),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text(dates),
                  Text(
                    '${room.total(stay)} zł',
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
          Text('Liczba nocy: ${stay.nights} · ${room.price} zł / noc'),
          if (status == ReservationStatus.current ||
              status == ReservationStatus.upcoming)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => confirmCancel(context, dates),
                style: TextButton.styleFrom(foregroundColor: colors.error),
                child: const Text('Anuluj rezerwację'),
              ),
            ),
        ],
      ),
    );
  }
}
