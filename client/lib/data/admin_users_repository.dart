import '../features/auth/account.dart';
import 'hotel_api.dart';

abstract interface class AdminUsersRepository {
  Future<List<Account>> users();
}

class DemoAdminUsersRepository implements AdminUsersRepository {
  DemoAdminUsersRepository(this.auth, this.viewer);
  final DemoAuth auth;
  final Account viewer;

  @override
  Future<List<Account>> users() async => auth.searchUsers(viewer);
}

class ApiAdminUsersRepository implements AdminUsersRepository {
  ApiAdminUsersRepository(this.api);
  final HotelApi api;

  @override
  Future<List<Account>> users() => api.request(
    'admin/users',
    (data) => (data as List).cast<JsonObject>().map((user) {
      final id = user['id'] as String;
      if (id.isEmpty) throw const FormatException('Brak ID użytkownika');
      return Account(
        user['name'] as String,
        user['email'] as String,
        switch (user['role']) {
          'ADMIN' => Role.admin,
          'GUEST' => Role.guest,
          _ => throw const FormatException('Nieznana rola'),
        },
        id: id,
        enabled: user['enabled'] as bool,
      );
    }).toList(),
  );
}
