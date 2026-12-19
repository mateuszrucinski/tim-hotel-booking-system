import '../rooms/catalog.dart';

enum ReservationStatus {
  current('Bieżąca'),
  upcoming('Nadchodząca'),
  checkedIn('Zameldowano'),
  checkedOut('Wymeldowano'),
  completed('Zakończona'),
  cancelled('Anulowana');

  const ReservationStatus(this.label);
  final String label;

  static ReservationStatus of(Reservation booking, DateTime today) =>
      switch (booking.status) {
        BookingStatus.checkedIn => checkedIn,
        BookingStatus.checkedOut => checkedOut,
        BookingStatus.cancelled => cancelled,
        BookingStatus.active => switch (booking.period(today)) {
          Period.current => current,
          Period.upcoming => upcoming,
          Period.history => completed,
        },
      };
}

List<Reservation> filterReservations(
  List<Reservation> bookings, {
  required DateTime today,
  String query = '',
  String? guestEmail,
  String? guestId,
  ReservationStatus? status,
  Stay? dates,
}) {
  final text = query.trim().toLowerCase();
  final results = bookings.where((booking) {
    if (guestId != null && booking.guestId != guestId) return false;
    if (guestEmail != null &&
        booking.owner.toLowerCase() != guestEmail.toLowerCase()) {
      return false;
    }
    if (status != null && ReservationStatus.of(booking, today) != status) {
      return false;
    }
    if (dates != null && !booking.stay.overlaps(dates)) return false;
    return booking.owner.toLowerCase().contains(text) ||
        (booking.guestName?.toLowerCase().contains(text) ?? false) ||
        booking.code.toLowerCase().contains(text) ||
        booking.room.number.toString().contains(text);
  }).toList();

  results.sort((a, b) {
    final group = a.period(today);
    final order = group.index.compareTo(b.period(today).index);
    if (order != 0) return order;
    final start = a.stay.start.compareTo(b.stay.start);
    if (start == 0) return a.code.compareTo(b.code);
    return group == Period.history ? -start : start;
  });
  return results;
}
