import 'dart:convert';

import 'account.dart';

/// Sesja użytkownika obsługiwana przez zewnętrzny serwer logowania (Keycloak).
///
/// Ekrany zależą tylko od tego interfejsu, więc w testach można podstawić atrapę,
/// a implementacja z pakietem `oidc` siedzi w `keycloak_session.dart`.
abstract interface class AuthSession {
  /// Przywraca wcześniejsze logowanie (np. po odświeżeniu strony). `null`, gdy nikt nie jest zalogowany.
  Future<Account?> restore();

  /// Otwiera stronę logowania Keycloaka. `null`, gdy użytkownik przerwał logowanie.
  Future<Account?> login();

  /// Otwiera stronę rejestracji Keycloaka. Nowe konto dostaje rolę GUEST.
  Future<Account?> register();

  /// Kończy sesję w aplikacji i w Keycloaku.
  Future<void> logout();

  /// Aktualny access token do nagłówka `Authorization: Bearer ...` (odświeżany w razie potrzeby).
  Future<String?> accessToken({bool forceRefresh = false});
}

/// Token nie daje dostępu do aplikacji (brak roli GUEST lub ADMIN).
class MissingRoleException implements Exception {
  const MissingRoleException(this.roles);
  final List<String> roles;

  @override
  String toString() =>
      'Konto nie ma roli GUEST ani ADMIN (role z tokena: ${roles.join(', ')}).';
}

/// Odczytuje część z danymi (payload) tokena JWT. Podpisu nie sprawdza – to robi backend.
Map<String, dynamic> decodeJwtPayload(String token) {
  final parts = token.split('.');
  if (parts.length != 3) {
    throw const FormatException('Token JWT musi mieć trzy części.');
  }
  final json = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
  final payload = jsonDecode(json);
  if (payload is! Map<String, dynamic>) {
    throw const FormatException('Payload tokena nie jest obiektem JSON.');
  }
  return payload;
}

/// Role realmu z claimu `realm_access.roles` (tak samo czyta je backend).
List<String> realmRoles(Map<String, dynamic> claims) {
  final realmAccess = claims['realm_access'];
  if (realmAccess is! Map) return const [];
  final roles = realmAccess['roles'];
  if (roles is! List) return const [];
  return roles.whereType<String>().toList();
}

/// Rola w aplikacji. ADMIN ma pierwszeństwo, gdy konto ma obie role.
Role? roleFromClaims(Map<String, dynamic> claims) {
  final roles = realmRoles(claims).map((r) => r.toUpperCase()).toSet();
  if (roles.contains('ADMIN')) return Role.admin;
  if (roles.contains('GUEST')) return Role.guest;
  return null;
}

/// Buduje konto z claimów access tokena (role, `sub`) i id tokena (imię, e-mail).
Account accountFromClaims(
  Map<String, dynamic> accessClaims, [
  Map<String, dynamic> profileClaims = const {},
]) {
  final role = roleFromClaims(accessClaims);
  if (role == null) throw MissingRoleException(realmRoles(accessClaims));

  String? read(String key) {
    final value = profileClaims[key] ?? accessClaims[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  final email = read('email') ?? read('preferred_username') ?? '';
  return Account(
    read('name') ?? email,
    email.toLowerCase(),
    role,
    id: read('sub'),
  );
}
