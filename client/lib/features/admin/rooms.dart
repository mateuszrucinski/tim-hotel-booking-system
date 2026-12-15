import 'package:material_ui/material_ui.dart';

import '../rooms/catalog.dart';

class AdminRooms extends StatefulWidget {
  const AdminRooms({super.key, required this.catalog});
  final RoomCatalog catalog;
  @override
  State<AdminRooms> createState() => _AdminRoomsState();
}

class _AdminRoomsState extends State<AdminRooms> {
  RoomType? type;
  String query = '';
  Future<void> edit([Room? original]) async {
    final room = await showDialog<Room>(
      context: context,
      builder: (_) => _RoomForm(widget.catalog, original),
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
                  onPressed: () => edit(),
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
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edytuj pokój ${room.number}',
                                onPressed: () => edit(room),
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

class _RoomForm extends StatefulWidget {
  const _RoomForm(this.catalog, this.room);
  final RoomCatalog catalog;
  final Room? room;
  @override
  State<_RoomForm> createState() => _RoomFormState();
}

class _RoomFormState extends State<_RoomForm> {
  final form = GlobalKey<FormState>();
  late RoomType type = widget.room?.type ?? RoomType.single;
  late int number, price;
  String description = '';
  String? positive(String? text) => (int.tryParse(text ?? '') ?? 0) > 0
      ? null
      : 'Podaj dodatnią liczbę całkowitą.';
  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    return AlertDialog(
      scrollable: true,
      title: Text(room == null ? 'Nowy pokój' : 'Edycja pokoju ${room.number}'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: room?.number.toString(),
                readOnly: room != null,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Numer pokoju'),
                validator: (v) =>
                    positive(v) ??
                    (room == null && widget.catalog.hasNumber(int.parse(v!))
                        ? 'Ten numer jest już zajęty.'
                        : null),
                onSaved: (v) => number = int.parse(v!),
              ),
              DropdownButtonFormField<RoomType>(
                initialValue: type,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Typ pokoju'),
                items: [
                  for (final option in RoomType.values)
                    DropdownMenuItem(value: option, child: Text(option.label)),
                ],
                onChanged: (v) => type = v!,
              ),
              TextFormField(
                initialValue: room?.price.toString(),
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Cena za noc (zł)',
                ),
                validator: positive,
                onSaved: (v) => price = int.parse(v!),
              ),
              TextFormField(
                initialValue: room?.description,
                decoration: const InputDecoration(labelText: 'Opis'),
                maxLines: 2,
                onSaved: (v) => description = v!.trim(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Anuluj'),
        ),
        FilledButton(
          onPressed: () {
            if (!form.currentState!.validate()) return;
            form.currentState!.save();
            Navigator.pop(context, Room(number, type, price, description));
          },
          child: const Text('Zapisz'),
        ),
      ],
    );
  }
}
