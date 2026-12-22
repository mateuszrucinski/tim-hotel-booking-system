import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:oidc/oidc.dart';
import 'package:oidc_default_store/oidc_default_store.dart';

import '../../app/config.dart';
import 'account.dart';
import 'session.dart';

/// Logowanie przez Keycloak: OpenID Connect, Authorization Code + PKCE (pakiet `oidc`).
///
/// * Web: strona Keycloaka otwiera się w nowej karcie i wraca na `redirect.html`
///   (plik z pakietu `oidc` w `web/`), który przekazuje wynik do aplikacji.
/// * Android / iOS: przeglądarka systemowa wraca na [mobileRedirectUri]
///   (schemat `pl.tim.hotel` ustawiony w `android/app/build.gradle.kts`).
///
/// Tokeny są zapisywane przez `OidcDefaultStore` (web: localStorage, mobile: secure storage),
/// więc po odświeżeniu strony lub restarcie aplikacji sesja wraca bez ponownego logowania.
class KeycloakSession implements AuthSession {
  KeycloakSession(AppConfig config)
    : _manager = OidcUserManager.lazy(
        discoveryDocumentUri: OidcUtils.getOpenIdConfigWellKnownUri(
          config.issuer,
        ),
        clientCredentials: OidcClientAuthentication.none(
          clientId: config.clientId,
        ),
        store: OidcDefaultStore(),
        settings: OidcUserManagerSettings(
          redirectUri: redirectUri,
          postLogoutRedirectUri: redirectUri,
          scope: const ['openid', 'profile', 'email'],
          uiLocales: const ['pl'],
          options: const OidcPlatformSpecificOptions(
            web: OidcPlatformSpecificOptions_Web(
              navigationMode:
                  OidcPlatformSpecificOptions_Web_NavigationMode.newPage,
            ),
          ),
        ),
      );

  /// Musi być zarejestrowany w kliencie `hotel-frontend` w Keycloaku.
  static final mobileRedirectUri = Uri.parse('pl.tim.hotel:/oauth2redirect');

  static Uri get redirectUri =>
      kIsWeb ? Uri.base.resolve('/redirect.html') : mobileRedirectUri;

  final OidcUserManager _manager;
  Future<void>? _initialized;

  Future<void> _ready() => _initialized ??= _manager.init();

  @override
  Future<Account?> restore() async {
    await _ready();
    return _account(_manager.currentUser);
  }

  @override
  Future<Account?> login() async {
    await _ready();
    return _account(await _manager.loginAuthorizationCodeFlow());
  }

  @override
  Future<Account?> register() async {
    await _ready();
    // prompt=create: Keycloak od razu pokazuje formularz rejestracji zamiast logowania.
    return _account(
      await _manager.loginAuthorizationCodeFlow(promptOverride: ['create']),
    );
  }

  @override
  Future<void> logout() async {
    await _ready();
    await _manager.logout();
  }

  @override
  Future<String?> accessToken({bool forceRefresh = false}) async {
    await _ready();
    return _manager.getAccessToken(forceRefresh: forceRefresh);
  }

  Future<Account?> _account(OidcUser? user) async {
    final token = user?.token.accessToken;
    if (user == null || token == null) return null;
    try {
      return accountFromClaims(decodeJwtPayload(token), user.aggregatedClaims);
    } on MissingRoleException {
      // Bez roli nie wpuszczamy do aplikacji i nie trzymamy tokenów tego konta.
      await _manager.forgetUser();
      rethrow;
    }
  }
}
