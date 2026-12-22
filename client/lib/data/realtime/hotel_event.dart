import 'dart:convert';

import '../../features/rooms/catalog.dart';
import '../hotel_api.dart';

/// Po każdym połączeniu trzeba uzupełnić zmiany, które mogły nas ominąć.
sealed class HotelEvent {
  const HotelEvent();

  bool get affectsReservations =>
      this is LiveConnected || this is ReservationChanged;

  bool affectsRooms(Stay window, {int? roomNumber}) => switch (this) {
    LiveConnected() => true,
    RoomChanged(:final number) => roomNumber == null || roomNumber == number,
    AvailabilityChanged(:final number, :final stay) =>
      (roomNumber == null || roomNumber == number) && stay.overlaps(window),
    _ => false,
  };

  static HotelEvent? parse(String text) {
    try {
      return switch (jsonDecode(text)) {
        {'type': 'authenticated', 'expiresAt': String value} => LiveConnected(
          DateTime.parse(value),
        ),
        {'type': 'reservationChanged', 'code': String code}
            when code.isNotEmpty =>
          ReservationChanged(code),
        {
          'type': 'roomChanged',
          'roomNumber': int number,
          'change': 'CREATED' || 'UPDATED' || 'DELETED',
        }
            when number > 0 =>
          RoomChanged(number),
        {
          'type': 'availabilityChanged',
          'roomNumber': int number,
          'from': String from,
          'to': String to,
        }
            when number > 0 =>
          _availability(number, from, to),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  static AvailabilityChanged? _availability(
    int number,
    String from,
    String to,
  ) {
    final start = DateTime.parse(from);
    final end = DateTime.parse(to);
    if (apiDate(start) != from || apiDate(end) != to || !start.isBefore(end)) {
      return null;
    }
    return AvailabilityChanged(number, Stay(start, end));
  }
}

final class LiveConnected extends HotelEvent {
  const LiveConnected(this.expiresAt);
  final DateTime expiresAt;
}

final class LiveDisconnected extends HotelEvent {
  const LiveDisconnected({required this.retrying});
  final bool retrying;
}

final class AvailabilityChanged extends HotelEvent {
  const AvailabilityChanged(this.number, this.stay);
  final int number;
  final Stay stay;
}

final class RoomChanged extends HotelEvent {
  const RoomChanged(this.number);
  final int number;
}

final class ReservationChanged extends HotelEvent {
  const ReservationChanged(this.code);
  final String code;
}
