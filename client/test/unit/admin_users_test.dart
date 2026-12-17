import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/admin/reservation_filters.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/rooms/catalog.dart';

void main() {
  test('Lista kont jest dostępna tylko dla administratora z katalogu', () {
    final auth = DemoAuth();
    expect(auth.searchUsers(DemoAccount.anna), isEmpty);
    const unknown = DemoAccount('Inny', 'other@example.com', Role.admin);
    expect(auth.searchUsers(unknown), isEmpty);
    expect(auth.searchUsers(DemoAccount.admin), [
      DemoAccount.anna,
      DemoAccount.jan,
      DemoAccount.admin,
    ]);
  });

  test('Wyszukiwanie łączy imię, nazwisko lub e-mail z rolą i uwzględnia rejestrację', () {
    final auth = DemoAuth();
    final admin = auth.login('admin@example.com', 'demo123')!;
    auth.register('Ola Kot', 'OLA@hotel.pl', 'test1234');
    expect(auth.searchUsers(admin, role: Role.guest), hasLength(3));
    expect(auth.searchUsers(admin, role: Role.admin), [admin]);
    for (final query in [' ola ', 'KOT', '@HOTEL.PL']) {
      expect(
        auth.searchUsers(admin, query: query, role: Role.guest).single.email,
        'ola@hotel.pl',
      );
      expect(auth.searchUsers(admin, query: query, role: Role.admin), isEmpty);
    }
    expect(auth.searchUsers(admin, query: 'ZIELIŃSKA'), [admin]);
  });

  test('Przejście z konta gościa wymaga pełnej zgodności e-maila', () {
    final today = DateTime(2026, 1, 1);
    final catalog = RoomCatalog.demo(today);
    catalog.reserve(
      'joanna@example.com',
      catalog.rooms.first,
      Stay(today, DateTime(2026, 1, 2)),
    );
    final results = filterReservations(
      catalog.forAdmin(DemoAccount.admin),
      today: today,
      guestEmail: DemoAccount.anna.email,
    );
    expect(results, hasLength(3));
    expect(results.map((r) => r.owner), everyElement(DemoAccount.anna.email));
  });
}
