enum Role {
  guest(['Pokoje', 'Moje rezerwacje']),
  admin(['Pokoje', 'Rezerwacje', 'Użytkownicy']);

  const Role(this.sections);
  final List<String> sections;
}

/// Zalogowany użytkownik – z trybu demonstracyjnego albo z tokena Keycloaka.
class Account {
  const Account(this.name, this.email, this.role, {this.id});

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
