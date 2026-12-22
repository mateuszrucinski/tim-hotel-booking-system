import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/auth/session.dart';
import 'package:hotel_booking_frontend/main.dart';
import 'package:material_ui/material_ui.dart';

class FakeSession implements AuthSession {
  FakeSession({this.restored, this.loginResult, this.loginError});

  final Account? restored;
  final Account? loginResult;
  final Object? loginError;
  final calls = <String>[];

  @override
  Future<Account?> restore() async {
    calls.add('restore');
    return restored;
  }

  @override
  Future<Account?> login() async {
    calls.add('login');
    if (loginError != null) throw loginError!;
    return loginResult;
  }

  @override
  Future<Account?> register() async {
    calls.add('register');
    return loginResult;
  }

  @override
  Future<void> logout() async => calls.add('logout');

  @override
  Future<String?> accessToken({bool forceRefresh = false}) async => null;
}

const anna = Account('Anna Kowalska', 'anna@example.com', Role.guest, id: '1');
const admin = Account('Maria Zielińska', 'admin@example.com', Role.admin);

void main() {
  testWidgets('Tryb Keycloak: zamiast formularza przyciski logowania', (
    tester,
  ) async {
    final session = FakeSession();
    await tester.pumpWidget(HotelApp(session: session));
    await tester.pumpAndSettle();

    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('Zaloguj się'), findsOneWidget);
    expect(session.calls, ['restore']);
  });

  testWidgets('Logowanie gościa i wylogowanie kończy sesję w Keycloaku', (
    tester,
  ) async {
    final session = FakeSession(loginResult: anna);
    await tester.pumpWidget(HotelApp(session: session));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Zaloguj się'));
    await tester.pumpAndSettle();
    expect(find.text('Anna Kowalska'), findsOneWidget);
    expect(find.text('Moje rezerwacje'), findsWidgets);

    await tester.tap(find.byTooltip('Wyloguj'));
    await tester.pumpAndSettle();
    expect(session.calls, ['restore', 'login', 'logout']);
    expect(find.text('Zaloguj się'), findsOneWidget);
  });

  testWidgets('Zapisana sesja administratora otwiera panel bez logowania', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final session = FakeSession(restored: admin);
    await tester.pumpWidget(HotelApp(session: session));
    await tester.pumpAndSettle();

    expect(find.text('Maria Zielińska'), findsOneWidget);
    expect(find.text('Użytkownicy'), findsOneWidget);
  });

  testWidgets('Rejestracja otwiera stronę rejestracji Keycloaka', (
    tester,
  ) async {
    final session = FakeSession(loginResult: anna);
    await tester.pumpWidget(HotelApp(session: session));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Zarejestruj się'));
    await tester.pumpAndSettle();
    expect(session.calls, ['restore', 'register']);
    expect(find.text('Anna Kowalska'), findsOneWidget);
  });

  testWidgets('Konto bez roli i błąd połączenia pokazują komunikat', (
    tester,
  ) async {
    final noRole = FakeSession(loginError: const MissingRoleException(['x']));
    await tester.pumpWidget(HotelApp(session: noRole));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zaloguj się'));
    await tester.pumpAndSettle();
    expect(find.textContaining('nie ma roli GUEST ani ADMIN'), findsOneWidget);

    final offline = FakeSession(loginError: Exception('offline'));
    await tester.pumpWidget(HotelApp(key: UniqueKey(), session: offline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zaloguj się'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Nie udało się połączyć z serwerem logowania'),
      findsOneWidget,
    );
  });
}
