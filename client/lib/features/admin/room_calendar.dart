import 'package:material_ui/material_ui.dart';

import '../../data/admin_rooms_repository.dart';
import '../../data/realtime/hotel_event.dart';
import '../live_state.dart';
import '../load_error.dart';
import '../rooms/catalog.dart';

class RoomCalendar extends StatefulWidget {
  const RoomCalendar({
    super.key,
    required this.room,
    required this.repository,
    this.updates,
  });

  final Room room;
  final AdminRoomsRepository repository;
  final Stream<HotelEvent>? updates;

  @override
  State<RoomCalendar> createState() => _RoomCalendarState();
}

class _RoomCalendarState extends LiveState<RoomCalendar> {
  late DateTime month = DateUtils.addMonthsToMonthDate(DateTime.now(), 0);
  Future<Set<DateTime>>? nights;

  Stay get window => Stay(month, DateUtils.addMonthsToMonthDate(month, 1));

  @override
  Stream<HotelEvent>? get updates => widget.updates;

  @override
  void onHotelEvent(HotelEvent event) {
    if (event.affectsRooms(window, roomNumber: widget.room.number)) refresh();
  }

  Future<Set<DateTime>> load() =>
      widget.repository.occupiedNights(widget.room, window);

  void changeMonth(int offset) {
    setState(() {
      month = DateUtils.addMonthsToMonthDate(month, offset);
      nights = null;
    });
  }

  void refresh() => changeMonth(0);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = MaterialLocalizations.of(context);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Dostępność pokoju',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontFamily: 'serif',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Odśwież dostępność',
                  onPressed: refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            Row(
              children: [
                IconButton(
                  tooltip: 'Poprzedni miesiąc',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => changeMonth(-1),
                ),
                Expanded(
                  child: Text(
                    dates.formatMonthYear(month),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Następny miesiąc',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => changeMonth(1),
                ),
              ],
            ),
            FutureBuilder<Set<DateTime>>(
              future: nights ??= load(),
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 300,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return LoadError(snapshot.error!, refresh);
                }
                return _MonthGrid(month: month, occupied: snapshot.requireData);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.occupied});

  final DateTime month;
  final Set<DateTime> occupied;

  static const freeColor = Color(0xffe6f3ed);
  static const occupiedColor = Color(0xffd5d7da);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = MaterialLocalizations.of(context);
    final today = DateTime.now();
    final offset = month.weekday - DateTime.monday;
    final days = DateUtils.getDaysInMonth(month.year, month.month);

    Widget cell(int day) {
      if (day < 1 || day > days) return const SizedBox.shrink();
      final date = DateTime(month.year, month.month, day);
      final busy = occupied.contains(date);
      final current = DateUtils.isSameDay(date, today);
      final green = theme.colorScheme.primary;
      return Semantics(
        excludeSemantics: true,
        label:
            '${dates.formatFullDate(date)}, ${busy ? "noc zajęta" : "noc wolna"}',
        child: Container(
          margin: const EdgeInsets.all(2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: busy ? occupiedColor : freeColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: current ? green : Colors.transparent,
              width: 2,
            ),
          ),
          child: Text(
            '$day',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: busy ? const Color(0xff51565b) : green,
              fontWeight: current ? FontWeight.bold : FontWeight.w500,
              decoration: busy ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Table(
          children: [
            TableRow(
              children: [
                for (final name in const [
                  'Pn',
                  'Wt',
                  'Śr',
                  'Cz',
                  'Pt',
                  'So',
                  'Nd',
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
              ],
            ),
            for (var start = 1 - offset; start <= days; start += 7)
              TableRow(children: [for (var i = 0; i < 7; i++) cell(start + i)]),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 20,
          runSpacing: 6,
          children: [
            legend(freeColor, 'Wolne noce · ${days - occupied.length}'),
            legend(occupiedColor, 'Zajęte noce · ${occupied.length}'),
          ],
        ),
      ],
    );
  }

  Widget legend(Color color, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.square_rounded, color: color, size: 18),
      const SizedBox(width: 6),
      Text(text),
    ],
  );
}
