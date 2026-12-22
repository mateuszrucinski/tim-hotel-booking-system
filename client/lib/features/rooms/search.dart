import 'package:material_ui/material_ui.dart';

import '../../data/guest_repository.dart';
import '../../data/hotel_api.dart';
import '../../data/local/saved_searches.dart';
import '../../data/realtime/hotel_event.dart';
import '../currency/price_format.dart';
import '../live_state.dart';
import '../load_error.dart';
import 'catalog.dart';
import 'saved_search_dialogs.dart';

class RoomSearch extends StatefulWidget {
  const RoomSearch({
    super.key,
    required this.repository,
    required this.onBook,
    this.savedSearches,
    this.updates,
    this.priceFormat = const PriceFormat.pln(),
    this.version = 0,
  });
  final GuestRepository repository;
  final SavedSearches? savedSearches;
  final Stream<HotelEvent>? updates;
  final PriceFormat priceFormat;
  final int version;
  final void Function(Room, Stay)? onBook;
  @override
  State<RoomSearch> createState() => _RoomSearchState();
}

class _RoomSearchState extends LiveState<RoomSearch> {
  DateTime get today => DateUtils.dateOnly(DateTime.now());
  Stay get initial => Stay(today, DateUtils.addDaysToDate(today, 1));
  SavedSearch? editing;
  bool saving = false;
  late Stay stay = initial;
  RoomType? type;
  RangeValues fullRange = const RangeValues(0, 600);
  late RangeValues prices = fullRange;
  List<Room> results = [];
  bool loading = true;
  HotelException? error;
  int request = 0;

  @override
  Stream<HotelEvent>? get updates => widget.updates;

  @override
  void onHotelEvent(HotelEvent event) {
    if (event.affectsRooms(stay)) search(background: true);
  }

  @override
  void initState() {
    super.initState();
    search();
  }

  @override
  void didUpdateWidget(RoomSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.version != oldWidget.version ||
        widget.repository != oldWidget.repository) {
      search();
    }
  }

  Future<void> search({bool background = false}) async {
    final current = ++request;
    setState(() {
      loading = true;
      if (!background) results = [];
      error = null;
    });
    try {
      final rooms = await widget.repository.search(
        stay,
        type: type,
        min: prices.start.round(),
        max: prices.end == fullRange.end ? null : prices.end.round(),
      );
      // Szybka zmiana filtrów może odwrócić kolejność odpowiedzi.
      if (!mounted || current != request) return;
      setState(() {
        results = rooms;
        loading = false;
        for (final room in rooms) {
          if (room.price > fullRange.end) {
            fullRange = RangeValues(0, (room.price / 100).ceil() * 100.0);
            prices = RangeValues(prices.start, fullRange.end);
          }
        }
      });
    } on HotelException catch (e) {
      if (!mounted || current != request) return;
      setState(() {
        error = e;
        results = [];
        loading = false;
      });
    }
  }

  void reset() {
    editing = null;
    stay = initial;
    type = null;
    prices = fullRange;
    search();
  }

  Future<Stay?> chooseDates(Stay? current) async {
    final dates = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 2, today.month, today.day),
      initialDateRange: current == null || current.start.isBefore(today)
          ? null
          : DateTimeRange(start: current.start, end: current.end),
      helpText: 'Termin pobytu',
      saveText: 'Wybierz',
    );
    if (!mounted || dates == null) return null;
    if (dates.start == dates.end) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wybierz co najmniej jedną noc.')),
      );
      return null;
    }
    final selected = Stay(dates.start, dates.end);
    if (selected.nights > 30) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wybierz pobyt do 30 nocy.')),
      );
      return null;
    }
    return selected;
  }

  Future<void> pickDates() async {
    final selected = await chooseDates(stay);
    if (!mounted || selected == null) return;
    stay = selected;
    search();
  }

  Future<void> saveSearch() async {
    final original = editing;
    if (stay.start.isBefore(today)) {
      final selected = await chooseDates(null);
      if (!mounted || selected == null) return;
      stay = selected;
      search();
    }
    final name = await showDialog<String>(
      context: context,
      builder: (_) => SearchNameDialog(original: original?.name),
    );
    if (!mounted || name == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => saving = true);
    try {
      await widget.savedSearches!.save(
        SavedSearch(
          id: original?.id,
          name: name,
          stay: stay,
          type: type,
          min: prices.start.round(),
          max: prices.end == fullRange.end ? null : prices.end.round(),
        ),
      );
      if (!mounted) return;
      editing = null;
      messenger.showSnackBar(
        const SnackBar(content: Text('Zapisano wyszukiwanie.')),
      );
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Nie udało się zapisać wyszukiwania na urządzeniu.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> openSearches() async {
    final choice = await showDialog<SearchChoice>(
      context: context,
      builder: (_) =>
          SavedSearchDialog(widget.savedSearches!, widget.priceFormat),
    );
    if (!mounted || choice == null) return;
    final saved = choice.search;
    final dates = saved.expired(today) ? await chooseDates(null) : saved.stay;
    if (!mounted || dates == null) return;
    editing = choice.edit ? saved : null;
    stay = dates;
    type = saved.type;
    // Ostatnia pozycja suwaka oznacza brak górnego limitu.
    final limit = saved.max ?? saved.min;
    if (limit >= fullRange.end) {
      fullRange = RangeValues(0, (limit ~/ 100 + 1) * 100.0);
    }
    prices = RangeValues(
      saved.min.toDouble(),
      saved.max?.toDouble() ?? fullRange.end,
    );
    search();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final green = theme.colorScheme.primary;
    final format = MaterialLocalizations.of(context).formatCompactDate;
    final money = widget.priceFormat;
    final n = stay.nights;
    final nights =
        "$n ${n == 1
            ? 'noc'
            : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14)
            ? 'noce'
            : 'nocy'}";
    return SingleChildScrollView(
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1040),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'HOTEL PANORAMA',
                style: TextStyle(
                  color: green,
                  letterSpacing: 2,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Znajdź pokój',
                style: TextStyle(
                  fontFamily: 'serif',
                  color: green,
                  fontSize: 34,
                ),
              ),
              const SizedBox(height: 16),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (editing != null) ...[
                            Text(
                              'Edytujesz „${editing!.name}”',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                          ],
                          OutlinedButton.icon(
                            onPressed: pickDates,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: Text(
                              '${format(stay.start)}  –  ${format(stay.end)}',
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<RoomType>(
                            key: ValueKey(type),
                            initialValue: type,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Typ pokoju',
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem<RoomType>(
                                child: Text('Wszystkie'),
                              ),
                              for (final option in RoomType.values)
                                DropdownMenuItem(
                                  value: option,
                                  child: Text(option.label),
                                ),
                            ],
                            onChanged: (value) {
                              type = value;
                              search();
                            },
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Cena za noc   ${money.range(prices.start.round(), prices.end.round())}',
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 52,
                      child: RangeSlider(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        values: prices,
                        semanticFormatterCallback: (v) =>
                            money.format(v.round()),
                        max: fullRange.end,
                        divisions: (fullRange.end ~/ 10).clamp(1, 100),
                        onChanged: (value) => setState(() {
                          prices = value;
                          request++;
                          results = [];
                          error = null;
                          loading = true;
                        }),
                        onChangeEnd: (_) => search(),
                      ),
                    ),
                    if (widget.savedSearches != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              onPressed: saving ? null : saveSearch,
                              icon: const Icon(Icons.bookmark_add_outlined),
                              label: Text(
                                editing == null
                                    ? 'Zapisz wyszukiwanie'
                                    : 'Zapisz zmiany',
                              ),
                            ),
                            TextButton.icon(
                              onPressed: saving
                                  ? null
                                  : editing == null
                                  ? openSearches
                                  : reset,
                              icon: Icon(
                                editing == null
                                    ? Icons.bookmarks_outlined
                                    : Icons.close,
                              ),
                              label: Text(
                                editing == null ? 'Zapisane' : 'Anuluj edycję',
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    loading || error != null
                        ? 'Dostępne pokoje'
                        : 'Dostępne pokoje · ${results.length}',
                    style: theme.textTheme.titleMedium,
                  ),
                  TextButton(
                    onPressed: reset,
                    child: const Text('Wyczyść filtry'),
                  ),
                ],
              ),
              if (loading)
                const LinearProgressIndicator()
              else if (error != null)
                LoadError(error!, search)
              else if (results.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Brak wolnych pokoi. Zmień termin lub filtry.',
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final room in results)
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
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: const Color(0xffe6f0eb),
                              foregroundColor: green,
                              child: Icon(switch (room.type) {
                                RoomType.single => Icons.single_bed_outlined,
                                RoomType.doubleRoom => Icons.bed_outlined,
                                RoomType.suite => Icons.weekend_outlined,
                              }),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${room.type.label} · ${room.number}',
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(room.description),
                        const Divider(height: 24),
                        Wrap(
                          spacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              money.format(room.total(stay)),
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text('$nights × ${money.format(room.price)}'),
                            FilledButton(
                              onPressed: widget.onBook == null
                                  ? null
                                  : () => widget.onBook!(room, stay),
                              child: const Text('Rezerwuj'),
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
      ),
    );
  }
}
