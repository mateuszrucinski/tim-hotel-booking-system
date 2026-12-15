import 'package:material_ui/material_ui.dart';

import 'features/rooms/search.dart';

import 'features/auth/account.dart';

class Dashboard extends StatefulWidget {
  const Dashboard(this.account, {super.key});
  final DemoAccount account;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final sections = widget.account.role.sections;
    const icons = [
      Icons.bed_outlined,
      Icons.event_outlined,
      Icons.people_outline,
    ];
    final wide = MediaQuery.sizeOf(context).width >= 800;
    void select(int value) => setState(() => index = value);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.account.name),
        actions: [
          IconButton(
            tooltip: 'Wyloguj',
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              selectedIndex: index,
              onDestinationSelected: select,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (var i = 0; i < sections.length; i++)
                  NavigationRailDestination(
                    icon: Icon(icons[i]),
                    label: Text(sections[i]),
                  ),
              ],
            ),
          Expanded(
            child: widget.account.role == Role.guest
                ? IndexedStack(
                    index: index,
                    children: const [
                      RoomSearch(),
                      Center(
                        child: Text("Moje rezerwacje\nSekcja w przygotowaniu"),
                      ),
                    ],
                  )
                : Center(
                    child: Text(
                      '${sections[index]}\nSekcja w przygotowaniu',
                      textAlign: TextAlign.center,
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: select,
              destinations: [
                for (var i = 0; i < sections.length; i++)
                  NavigationDestination(
                    icon: Icon(icons[i]),
                    label: sections[i],
                  ),
              ],
            ),
    );
  }
}
