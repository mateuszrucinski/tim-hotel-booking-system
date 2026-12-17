import 'package:material_ui/material_ui.dart';

import '../rooms/catalog.dart';
import 'room_form.dart';

class AdminRooms extends StatefulWidget {
  const AdminRooms({super.key, required this.catalog});
  final RoomCatalog catalog;
  @override
  State<AdminRooms> createState() => _AdminRoomsState();
}

class _AdminRoomsState extends State<AdminRooms> {
  RoomType? type;
  String query = '';

  Future<void> openRoomForm([Room? original]) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final room = await Navigator.push<Room>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RoomFormScreen(catalog: widget.catalog, original: original),
      ),
    );
    if (!mounted || room == null) return;
    final saved = widget.catalog.saveRoom(room, original: original);
    if (saved) {
      setState(() {
        if (type != room.type) type = null;
        if (!room.number.toString().contains(query)) {
          query = '';
          search.clear();
        }
      });
      final message = original == null
          ? 'Dodano pokój ${room.number}.'
          : 'Zapisano zmiany w pokoju ${room.number}.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nie udało się zapisać pokoju.')),
      );
    }
  }

  Future<void> remove(Room room) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Usunąć pokój ${room.number}?'),
        content: const Text('Pokój zniknie z oferty hotelu.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Usuń'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    if (widget.catalog.removeRoom(room, DateUtils.dateOnly(DateTime.now()))) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nie można usunąć pokoju z bieżącą lub przyszłą rezerwacją.',
          ),
        ),
      );
    }
  }

  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rooms = widget.catalog.rooms
        .where(
          (r) =>
              (type == null || r.type == type) &&
              r.number.toString().contains(query),
        )
        .toList();
    final today = DateUtils.dateOnly(DateTime.now());
    final night = Stay(today, DateUtils.addDaysToDate(today, 1));
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              'HOTEL PANORAMA   /   ADMINISTRACJA',
              style: TextStyle(
                color: theme.colorScheme.primary,
                fontSize: 11,
                letterSpacing: 1.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 10,
              children: [
                Text(
                  'Pokoje · ${rooms.length}',
                  style: TextStyle(
                    fontFamily: 'serif',
                    color: theme.colorScheme.primary,
                    fontSize: 32,
                  ),
                ),
                FilledButton.icon(
                  onPressed: openRoomForm,
                  icon: const Icon(Icons.add),
                  label: const Text('Dodaj pokój'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: TextField(
                    controller: search,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Numer pokoju',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => setState(() => query = v.trim()),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: DropdownButtonFormField<RoomType>(
                    key: ValueKey(type),
                    initialValue: type,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Typ pokoju',
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<RoomType>(
                        child: Text('Wszystkie'),
                      ),
                      for (final value in RoomType.values)
                        DropdownMenuItem(
                          value: value,
                          child: Text(value.label),
                        ),
                    ],
                    onChanged: (v) => setState(() => type = v),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    search.clear();
                    setState(() {
                      type = null;
                      query = '';
                    });
                  },
                  child: const Text('Wyczyść filtry'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (rooms.isEmpty) const Text('Brak pokoi spełniających kryteria.'),
            for (final room in rooms)
              Card(
                color: Colors.white,
                elevation: 0,
                margin: const EdgeInsets.symmetric(vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xffdedfd9)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pokój ${room.number} · ${room.type.label}',
                        style: theme.textTheme.titleMedium,
                      ),
                      if (room.description.isNotEmpty) Text(room.description),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${room.price} zł / noc',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            widget.catalog.available(room, night)
                                ? 'Dziś wolny'
                                : 'Dziś zarezerwowany',
                            style: TextStyle(color: theme.colorScheme.primary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          IconButton(
                            tooltip: 'Edytuj pokój ${room.number}',
                            onPressed: () => openRoomForm(room),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Usuń pokój ${room.number}',
                            onPressed: () => remove(room),
                            icon: const Icon(Icons.delete_outline),
                            color: theme.colorScheme.error,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
