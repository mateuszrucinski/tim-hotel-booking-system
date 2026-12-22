import 'package:material_ui/material_ui.dart';

import '../currency/price_format.dart';
import '../rooms/catalog.dart';

String _dates(BuildContext context, Stay stay) {
  final format = MaterialLocalizations.of(context).formatCompactDate;
  return '${format(stay.start)} – ${format(stay.end)}';
}

Future<bool> confirmBooking(
  BuildContext context,
  Room room,
  Stay stay, {
  required PriceFormat prices,
  BookingAction? action,
  num? totalPrice,
}) async {
  final total = totalPrice ?? room.total(stay);
  final summary = [
    '${room.type.label} · ${room.number}',
    _dates(context, stay),
    if (prices.currency == Currency.pln)
      'Razem: ${pln(total)}'
    else ...[
      'Orientacyjnie: ${prices.format(total)}',
      'Kwota rezerwacji: ${pln(total)}',
    ],
  ].join('\n');
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(switch (action) {
            null => 'Potwierdź rezerwację',
            BookingAction.cancel => 'Anulować rezerwację?',
            BookingAction.checkIn => 'Zameldować się?',
            BookingAction.checkOut => 'Wymeldować się?',
          }),
          content: Text(summary),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Wróć'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(
                action == BookingAction.cancel ? 'Tak, anuluj' : 'Potwierdź',
              ),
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
    required this.onChange,
    this.prices = const PriceFormat.pln(),
  });
  final List<Reservation> bookings;
  final PriceFormat prices;
  final VoidCallback onSearch;
  final void Function(Reservation, BookingAction)? onChange;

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
                    prices: prices,
                    today: today,
                    onChange: onChange,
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
    required this.prices,
    required this.today,
    required this.onChange,
  });
  final Reservation booking;
  final PriceFormat prices;
  final DateTime today;
  final void Function(Reservation, BookingAction)? onChange;
  @override
  Widget build(BuildContext context) {
    final room = booking.room;
    final stay = booking.stay;
    final colors = Theme.of(context).colorScheme;
    final status = switch (booking.status) {
      BookingStatus.active =>
        booking.period(today) == Period.history ? 'Zakończona' : 'Potwierdzona',
      BookingStatus.cancelled => 'Anulowana',
      BookingStatus.checkedIn => 'Zameldowano',
      BookingStatus.checkedOut => 'Wymeldowano',
    };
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
            if (room.description.isNotEmpty) Text(room.description),
            const Divider(height: 24),
            Wrap(
              spacing: 18,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Razem: ${prices.format(booking.totalPrice)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final action in BookingAction.values)
                  if (booking.allows(action, today))
                    TextButton(
                      onPressed: onChange == null
                          ? null
                          : () async {
                              final confirmed = await confirmBooking(
                                context,
                                room,
                                stay,
                                prices: prices,
                                action: action,
                                totalPrice: booking.totalPrice,
                              );
                              if (context.mounted && confirmed) {
                                onChange!(booking, action);
                              }
                            },
                      child: Text(
                        switch (action) {
                          BookingAction.cancel => 'Anuluj rezerwację',
                          BookingAction.checkIn => 'Zamelduj się',
                          BookingAction.checkOut => 'Wymelduj się',
                        },
                        style: action == BookingAction.cancel
                            ? TextStyle(color: colors.error)
                            : null,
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
