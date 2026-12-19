enum Role {
  guest('Gość', ['Pokoje', 'Moje rezerwacje']),
  admin('Administrator', ['Pokoje', 'Rezerwacje', 'Użytkownicy']);

  const Role(this.label, this.sections);
  final String label;
  final List<String> sections;
}

/// Zalogowany użytkownik – z trybu demonstracyjnego albo z tokena Keycloaka.
class Account {
  const Account(
    this.name,
    this.email,
    this.role, {
    this.id,
    this.enabled = true,
  });
  final bool enabled;

  /// Stałe ID użytkownika (claim `sub` z Keycloaka). W trybie demo brak.
  final String? id;
  final String name;
  final String email;
  final Role role;
}

class DemoAccount extends Account {
  static const anna = DemoAccount(
    'Anna Kowalska',
    'anna@example.com',
    Role.guest,
  );
  static const jan = DemoAccount('Jan Nowak', 'jan@example.com', Role.guest);
  static const admin = DemoAccount(
    'Maria Zielińska',
    'admin@example.com',
    Role.admin,
  );

  const DemoAccount(super.name, super.email, super.role);
}

class DemoAuth {
  final _accounts = {
    for (final account in [
      DemoAccount.anna,
      DemoAccount.jan,
      DemoAccount.admin,
    ])
      account.email: (account, 'demo123'),
  };

  List<DemoAccount> searchUsers(
    Account viewer, {
    String query = '',
    Role? role,
  }) {
    if (viewer.role != Role.admin || _accounts[viewer.email]?.$1 != viewer) {
      return const [];
    }
    return filterUsers(
      _accounts.values.map((entry) => entry.$1),
      query: query,
      role: role,
    );
  }

  DemoAccount? login(String email, String password) {
    final entry = _accounts[email.trim().toLowerCase()];
    return entry != null && entry.$2 == password ? entry.$1 : null;
  }

  bool register(String name, String email, String password) {
    final address = email.trim().toLowerCase();
    if (_accounts.containsKey(address)) return false;
    _accounts[address] = (
      DemoAccount(name.trim(), address, Role.guest),
      password,
    );
    return true;
  }
}

List<T> filterUsers<T extends Account>(
  Iterable<T> users, {
  String query = '',
  Role? role,
}) {
  final text = query.trim().toLowerCase();
  return users.where((user) {
      if (role != null && user.role != role) return false;
      return user.email.toLowerCase().contains(text) ||
          user.name.toLowerCase().contains(text);
    }).toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
