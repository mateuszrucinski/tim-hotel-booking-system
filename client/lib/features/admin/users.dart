import 'package:material_ui/material_ui.dart';

import '../auth/account.dart';

class AdminUsers extends StatefulWidget {
  const AdminUsers({
    super.key,
    required this.searchUsers,
    required this.onShowReservations,
  });

  final List<DemoAccount> Function(String query, Role? role) searchUsers;
  final ValueChanged<DemoAccount> onShowReservations;

  @override
  State<AdminUsers> createState() => _AdminUsersState();
}

class _AdminUsersState extends State<AdminUsers> {
  final search = TextEditingController();
  Role? role;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void clearFilters() {
    search.clear();
    setState(() => role = null);
  }

  @override
  Widget build(BuildContext context) {
    final green = Theme.of(context).colorScheme.primary;
    final users = widget.searchUsers(search.text, role);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              'HOTEL PANORAMA   /   ADMINISTRACJA',
              style: TextStyle(
                color: green,
                fontSize: 11,
                letterSpacing: 1.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Użytkownicy · ${users.length}',
              style: TextStyle(fontFamily: 'serif', color: green, fontSize: 32),
            ),
            const SizedBox(height: 22),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final wide = width >= 600;
                return Wrap(
                  spacing: 16,
                  runSpacing: 14,
                  children: [
                    SizedBox(
                      width: wide ? width - 256 : width,
                      child: TextField(
                        controller: search,
                        decoration: const InputDecoration(
                          labelText: 'Imię, nazwisko lub e-mail',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    SizedBox(
                      width: wide ? 240 : width,
                      child: DropdownButtonFormField<Role>(
                        key: ValueKey(role),
                        initialValue: role,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Rola',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem(child: Text('Wszystkie')),
                          for (final option in Role.values)
                            DropdownMenuItem(
                              value: option,
                              child: Text(option.label),
                            ),
                        ],
                        onChanged: (value) => setState(() => role = value),
                      ),
                    ),
                  ],
                );
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: clearFilters,
                child: const Text('Wyczyść filtry'),
              ),
            ),
            if (users.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Brak użytkowników spełniających kryteria.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final user in users)
              _UserCard(
                user: user,
                onShowReservations: widget.onShowReservations,
              ),
          ],
        ),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user, required this.onShowReservations});

  final DemoAccount user;
  final ValueChanged<DemoAccount> onShowReservations;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final admin = user.role == Role.admin;
    final color = admin
        ? theme.colorScheme.tertiary
        : theme.colorScheme.primary;
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xffdedfd9)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.09),
              foregroundColor: color,
              child: Icon(
                admin
                    ? Icons.admin_panel_settings_outlined
                    : Icons.person_outline,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(user.name, style: theme.textTheme.titleMedium),
                  Text(user.email),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(
                        user.role.label,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: color,
                        ),
                      ),
                      if (!admin)
                        TextButton.icon(
                          onPressed: () => onShowReservations(user),
                          icon: const Icon(Icons.event_outlined),
                          label: const Text('Zobacz rezerwacje'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
