import 'package:material_ui/material_ui.dart';

import '../../data/admin_rooms_repository.dart';
import '../../data/hotel_api.dart';
import '../../data/realtime/hotel_event.dart';
import '../currency/price_format.dart';
import '../live_state.dart';
import '../load_error.dart';
import '../rooms/catalog.dart';
import 'room_form.dart';

class AdminRooms extends StatefulWidget {
  const AdminRooms({
    super.key,
    required this.repository,
    this.updates,
    this.prices = const PriceFormat.pln(),
  });
  final AdminRoomsRepository repository;
  final Stream<HotelEvent>? updates;
  final PriceFormat prices;
  @override
  State<AdminRooms> createState() => _AdminRoomsState();
}

class _AdminRoomsState extends LiveState<AdminRooms> {
  RoomType? type;
  String query = '';

  RoomInventory? inventory;
  HotelException? error;
  bool busy = false;
  bool reloadPending = false;

  Stay get tonight {
    final today = DateUtils.dateOnly(DateTime.now());
    return Stay(today, DateUtils.addDaysToDate(today, 1));
  }

  @override
  Stream<HotelEvent>? get updates => widget.updates;

  @override
  void onHotelEvent(HotelEvent event) {
    if (!event.affectsRooms(tonight)) return;
    if (busy) {
      reloadPending = true;
    } else {
      load();
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    reloadPending = false;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.repository.load(tonight);
      if (mounted) setState(() => inventory = result);
    } on HotelException catch (e) {
      if (!mounted) return;
      setState(() {
        inventory = null;
        error = e;
      });
    } finally {
      if (mounted) setState(() => busy = false);
      if (mounted && reloadPending) load();
    }
  }

  void message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> openRoomForm([Room? original]) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final numbers = {for (final r in inventory!.rooms) r.number};
    final room = await Navigator.push<Room>(
      context,
      MaterialPageRoute(
        builder: (_) => RoomFormScreen(
          repository: widget.repository,
          prices: widget.prices,
          numbers: numbers,
          updates: updates,
          original: original,
        ),
      ),
    );
    if (!mounted || room == null) return;
    if (type != room.type) type = null;
    if (!room.number.toString().contains(query)) {
      query = '';
      search.clear();
    }
    message(
      original == null
          ? 'Dodano pokój ${room.number}.'
          : 'Zapisano zmiany w pokoju ${room.number}.',
    );
    await load();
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
    setState(() => busy = true);
    try {
      await widget.repository.remove(room);
      if (!mounted) return;
      message('Usunięto pokój ${room.number}.');
    } on HotelException catch (e) {
      if (!mounted) return;
      message(e.message);
    }
    await load();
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
    final rooms = (inventory?.rooms ?? const <Room>[])
        .where(
          (r) =>
              (type == null || r.type == type) &&
              r.number.toString().contains(query),
        )
        .toList();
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
                  inventory == null ? 'Pokoje' : 'Pokoje · ${rooms.length}',
                  style: TextStyle(
                    fontFamily: 'serif',
                    color: theme.colorScheme.primary,
                    fontSize: 32,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Odśwież pokoje',
                      onPressed: busy ? null : load,
                      icon: const Icon(Icons.refresh),
                    ),
                    FilledButton.icon(
                      onPressed: busy || inventory == null
                          ? null
                          : openRoomForm,
                      icon: const Icon(Icons.add),
                      label: const Text('Dodaj pokój'),
                    ),
                  ],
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
            if (busy)
              const LinearProgressIndicator()
            else if (error != null)
              LoadError(error!, load)
            else if (rooms.isEmpty)
              Text(
                inventory!.rooms.isEmpty
                    ? 'Brak pokoi w ofercie.'
                    : 'Brak pokoi spełniających kryteria.',
              ),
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
                            '${widget.prices.format(room.price)} / noc',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            inventory!.available.contains(room.number)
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
                            onPressed: busy ? null : () => openRoomForm(room),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Usuń pokój ${room.number}',
                            onPressed: busy ? null : () => remove(room),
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
