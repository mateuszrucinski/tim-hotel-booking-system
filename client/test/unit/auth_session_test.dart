import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_booking_frontend/app/config.dart';
import 'package:hotel_booking_frontend/features/auth/account.dart';
import 'package:hotel_booking_frontend/features/auth/session.dart';

String jwt(Map<String, dynamic> payload) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'RS256'})}.${part(payload)}.podpis';
}

void main() {
  group('AppConfig', () {
    final page = Uri.parse('https://hotel.example.com/');

    test('domyślnie działa tryb demonstracyjny', () {
      final config = AppConfig.parse(
        authMode: 'demo',
        issuer: 'http://localhost:8180/realms/hotel',
        clientId: 'hotel-frontend',
        base: page,
      );
      expect(config.authMode, AuthMode.demo);
      expect(config.issuer.toString(), 'http://localhost:8180/realms/hotel');
    });

    test('względny issuer dopina się do adresu strony (wersja za nginx)', () {
      final config = AppConfig.parse(
        authMode: ' Keycloak ',
        issuer: '/auth/realms/hotel',
        clientId: 'hotel-frontend',
        base: page,
      );
      expect(config.authMode, AuthMode.keycloak);
      expect(
        config.issuer.toString(),
        'https://hotel.example.com/auth/realms/hotel',
      );
    });

    test('nieznany tryb kończy się czytelnym błędem', () {
      expect(
        () => AppConfig.parse(
          authMode: 'api',
          issuer: '/auth/realms/hotel',
          clientId: 'x',
          base: page,
        ),
        throwsArgumentError,
      );
    });
  });

  group('Token Keycloaka', () {
    test('odczytuje payload tokena JWT', () {
      final token = jwt({'sub': 'id-1', 'name': 'Żaneta Łęcka'});
      expect(decodeJwtPayload(token), {'sub': 'id-1', 'name': 'Żaneta Łęcka'});
    });

    test('odrzuca tekst, który nie jest tokenem JWT', () {
      expect(() => decodeJwtPayload('abc'), throwsFormatException);
    });

    test('gość: rola GUEST wśród ról domyślnych Keycloaka', () {
      final account = accountFromClaims(
        {
          'sub': 'f3a1',
          'preferred_username': 'anna@example.com',
          'realm_access': {
            'roles': ['default-roles-hotel', 'offline_access', 'GUEST'],
          },
        },
        {'name': 'Anna Kowalska', 'email': 'Anna@Example.com'},
      );
      expect(account.role, Role.guest);
      expect(account.id, 'f3a1');
      expect(account.name, 'Anna Kowalska');
      expect(account.email, 'anna@example.com');
    });

    test('ADMIN ma pierwszeństwo przed GUEST', () {
      final claims = {
        'realm_access': {
          'roles': ['GUEST', 'admin'],
        },
      };
      expect(roleFromClaims(claims), Role.admin);
    });

    test('brak nazwy: używa e-maila z access tokena', () {
      final account = accountFromClaims({
        'email': 'jan@example.com',
        'realm_access': {
          'roles': ['GUEST'],
        },
      });
      expect(account.name, 'jan@example.com');
    });

    test('konto bez roli GUEST/ADMIN nie wchodzi do aplikacji', () {
      expect(
        () => accountFromClaims({
          'realm_access': {
            'roles': ['offline_access'],
          },
        }),
        throwsA(isA<MissingRoleException>()),
      );
      expect(roleFromClaims({'realm_access': 'zły format'}), isNull);
      expect(roleFromClaims({}), isNull);
    });
  });
}
