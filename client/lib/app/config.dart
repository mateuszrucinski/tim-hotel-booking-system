/// Konfiguracja aplikacji przekazywana przy budowaniu przez `--dart-define`.
///
/// ```
/// flutter run -d chrome --web-port=3000 --dart-define=AUTH_MODE=keycloak
/// ```
///
/// | Klucz                | Domyślnie                              |
/// |----------------------|----------------------------------------|
/// | `AUTH_MODE`          | `demo` (formularz z kontami testowymi) |
/// | `KEYCLOAK_ISSUER`    | `http://localhost:8180/realms/hotel`   |
/// | `KEYCLOAK_CLIENT_ID` | `hotel-frontend`                       |
///
/// `KEYCLOAK_ISSUER` może być ścieżką względną (np. `/auth/realms/hotel`). Wtedy na webie
/// zostanie dopięta do adresu strony – tak działa wersja za nginx, gdzie aplikacja, API
/// i Keycloak są pod jednym adresem.
library;

enum AuthMode { demo, keycloak }

class AppConfig {
  const AppConfig({
    required this.authMode,
    required this.issuer,
    required this.clientId,
  });

  /// Konfiguracja z `--dart-define`. [base] to adres strony (na webie `Uri.base`).
  factory AppConfig.fromEnvironment(Uri base) => AppConfig.parse(
    authMode: const String.fromEnvironment('AUTH_MODE', defaultValue: 'demo'),
    issuer: const String.fromEnvironment(
      'KEYCLOAK_ISSUER',
      defaultValue: 'http://localhost:8180/realms/hotel',
    ),
    clientId: const String.fromEnvironment(
      'KEYCLOAK_CLIENT_ID',
      defaultValue: 'hotel-frontend',
    ),
    base: base,
  );

  factory AppConfig.parse({
    required String authMode,
    required String issuer,
    required String clientId,
    required Uri base,
  }) {
    final mode = AuthMode.values.firstWhere(
      (m) => m.name == authMode.trim().toLowerCase(),
      orElse: () => throw ArgumentError.value(
        authMode,
        'AUTH_MODE',
        'dozwolone wartości: demo, keycloak',
      ),
    );
    final parsed = Uri.parse(issuer.trim());
    return AppConfig(
      authMode: mode,
      issuer: parsed.hasScheme ? parsed : base.resolveUri(parsed),
      clientId: clientId.trim(),
    );
  }

  final AuthMode authMode;

  /// Adres realmu Keycloaka, np. `http://localhost:8180/realms/hotel`.
  final Uri issuer;
  final String clientId;
}
