import 'package:material_ui/material_ui.dart';

import 'catalog.dart';

class RoomSearch extends StatefulWidget {
  const RoomSearch({super.key, required this.catalog, required this.onBook});
  final RoomCatalog catalog;
  final void Function(Room, Stay) onBook;
  @override
  State<RoomSearch> createState() => _RoomSearchState();
}

class _RoomSearchState extends State<RoomSearch> {
  final today = DateUtils.dateOnly(DateTime.now());

  late final initial = Stay(today, DateUtils.addDaysToDate(today, 1));
  late Stay stay = initial;
  RoomType? type;
  late final fullRange = RangeValues(0, widget.catalog.priceLimit.toDouble());
  late RangeValues prices = fullRange;

  void reset() => setState(() {
    stay = initial;
    type = null;
    prices = fullRange;
  });

  Future<void> pickDates() async {
    final dates = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 2, today.month, today.day),
      initialDateRange: DateTimeRange(start: stay.start, end: stay.end),
      helpText: 'Termin pobytu',
      saveText: 'Wybierz',
    );
    if (!mounted || dates == null) return;
    if (dates.start == dates.end) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wybierz co najmniej jedną noc.')),
      );
      return;
    }
    setState(() => stay = Stay(dates.start, dates.end));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final green = theme.colorScheme.primary;
    final format = MaterialLocalizations.of(context).formatCompactDate;
    final results = widget.catalog.search(
      stay,
      type: type,
      min: prices.start.round(),
      max: prices.end.round(),
    );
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
                            onChanged: (value) => setState(() => type = value),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Cena za noc   ${prices.start.round()} – ${prices.end.round()} zł',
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
                        max: fullRange.end,
                        divisions: (fullRange.end ~/ 10).clamp(1, 100),
                        onChanged: (value) => setState(() => prices = value),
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
                    'Dostępne pokoje · ${results.length}',
                    style: theme.textTheme.titleMedium,
                  ),
                  TextButton(
                    onPressed: reset,
                    child: const Text('Wyczyść filtry'),
                  ),
                ],
              ),
              if (results.isEmpty)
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
                              '${room.total(stay)} zł',
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text('$nights × ${room.price} zł'),
                            FilledButton(
                              onPressed: () => widget.onBook(room, stay),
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
