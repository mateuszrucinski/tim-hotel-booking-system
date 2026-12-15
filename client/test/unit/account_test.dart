import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';

void main() {
  final auth = DemoAuth();
  test('Rejestracja tworzy gościa i chroni istniejące konta', () {
    final service = DemoAuth();
    expect(service.register('Ola', 'ola@example.com', 'test'), isTrue);
    expect(service.register('Inna', 'OLA@example.com', 'inne'), isFalse);
    expect(service.register('Inna', 'admin@example.com', 'inne'), isFalse);
    expect(service.login('ola@example.com', 'test')?.role, Role.guest);
  });
  test('Logowanie normalizuje tylko adres i odrzuca obce konto', () {
    expect(auth.login(' JAN@example.com ', 'demo123'), DemoAccount.jan);
    expect(auth.login('jan@example.com', 'demo123 '), isNull);
    expect(auth.login('other@example.com', 'demo123'), isNull);
  });
  test('Gość ma dostęp tylko do pokoi i własnych rezerwacji', () {
    expect(Role.guest.sections, ['Pokoje', 'Moje rezerwacje']);
    expect(Role.admin.sections, contains('Użytkownicy'));
  });
}
