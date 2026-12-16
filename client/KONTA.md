# Konta demonstracyjne – Hotel Panorama

| Osoba | Rola | E-mail | Hasło |
|---|---|---|---|
| Anna Kowalska | Gość | `anna@example.com` | `demo123` |
| Jan Nowak | Gość | `jan@example.com` | `demo123` |
| Maria Zielińska | Administrator | `admin@example.com` | `demo123` |

Dane do logowania w trybie demonstracyjnym aplikacji Flutter. Dodatkowe konta utworzone przez formularz rejestracji działają do restartu aplikacji.

Te same konta (z tym samym hasłem) są w realmie Keycloaka `hotel` (`keycloak/import/hotel-realm.json`), więc działają też w trybie `AUTH_MODE=keycloak`. Konta założone przez rejestrację w Keycloaku dostają rolę gościa i zostają w Keycloaku.
