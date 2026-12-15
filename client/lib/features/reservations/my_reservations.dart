import 'package:material_ui/material_ui.dart';

import '../rooms/catalog.dart';

String _dates(BuildContext context, Stay stay) {
  final format = MaterialLocalizations.of(context).formatCompactDate;
  return '${format(stay.start)} – ${format(stay.end)}';
}

Future<bool> confirmBooking(
  BuildContext context,
  Room room,
  Stay stay, {
  bool cancel = false,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(cancel ? 'Anulować rezerwację?' : 'Potwierdź rezerwację'),
          content: Text(
            '${room.type.label} · ${room.number}\n${_dates(context, stay)}\nRazem: ${room.total(stay)} zł',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Wróć'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(cancel ? 'Tak, anuluj' : 'Potwierdź'),
            ),
          ],
        ),
      ) ??
      false;
}

class MyReservations extends StatelessWidget {
  const MyReservations({
    super.key,
    required this.bookings,
    required this.onSearch,
    required this.onCancel,
  });
  final List<Reservation> bookings;
  final VoidCallback onSearch;
  final ValueChanged<Reservation> onCancel;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final theme = Theme.of(context);
    final green = theme.colorScheme.primary;
    final groups = {
      for (final period in Period.values)
        period: bookings.where((b) => b.period(today) == period).toList(),
    };
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'HOTEL PANORAMA',
              style: TextStyle(
                color: green,
                letterSpacing: 2,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Moje rezerwacje',
              style: TextStyle(fontFamily: 'serif', color: green, fontSize: 34),
            ),
            if (bookings.isEmpty) ...[
              const SizedBox(height: 48),
              Icon(Icons.event_available_outlined, color: green, size: 48),
              const SizedBox(height: 16),
              const Text(
                'Nie masz jeszcze rezerwacji.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Center(
                child: FilledButton(
                  onPressed: onSearch,
                  child: const Text('Znajdź pokój'),
                ),
              ),
            ],
            for (final entry in groups.entries)
              if (entry.value.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 8),
                  child: Text(
                    '${entry.key.label} · ${entry.value.length}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                for (final booking
                    in entry.key == Period.history
                        ? entry.value.reversed
                        : entry.value)
                  _BookingCard(
                    booking: booking,
                    period: entry.key,
                    onCancel: onCancel,
                  ),
              ],
          ],
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.period,
    required this.onCancel,
  });
  final Reservation booking;
  final Period period;
  final ValueChanged<Reservation> onCancel;
  @override
  Widget build(BuildContext context) {
    final room = booking.room;
    final stay = booking.stay;
    final colors = Theme.of(context).colorScheme;
    final status = booking.cancelled
        ? 'Anulowana'
        : period == Period.history
        ? 'Zakończona'
        : 'Potwierdzona';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xffdedfd9)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  booking.code,
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                Text(
                  status,
                  style: TextStyle(
                    color: booking.cancelled ? colors.error : colors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${room.type.label} · ${room.number}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(_dates(context, stay)),
            Text(room.description),
            const Divider(height: 24),
            Wrap(
              spacing: 18,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Razem: ${room.total(stay)} zł',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (period != Period.history)
                  TextButton(
                    onPressed: () async {
                      final confirmed = await confirmBooking(
                        context,
                        room,
                        stay,
                        cancel: true,
                      );
                      if (context.mounted && confirmed) onCancel(booking);
                    },
                    child: Text(
                      'Anuluj rezerwację',
                      style: TextStyle(color: colors.error),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
