import 'package:material_ui/material_ui.dart';

import '../../data/admin_rooms_repository.dart';
import '../../data/hotel_api.dart';
import '../../data/realtime/hotel_event.dart';
import '../currency/price_format.dart';
import '../rooms/catalog.dart';
import 'room_calendar.dart';

class RoomFormScreen extends StatelessWidget {
  const RoomFormScreen({
    super.key,
    required this.repository,
    required this.numbers,
    this.updates,
    this.prices = const PriceFormat.pln(),
    this.original,
  });

  final AdminRoomsRepository repository;
  final Stream<HotelEvent>? updates;
  final PriceFormat prices;
  final Set<int> numbers;
  final Room? original;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final room = original;
    return Scaffold(
      appBar: AppBar(title: const Text('Pokoje')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    room == null
                        ? 'Nowy pokój'
                        : 'Edycja pokoju ${room.number}',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 32,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    room == null
                        ? 'Po zapisaniu pokój pojawi się w ofercie hotelu.'
                        : 'Możesz zmienić typ pokoju, cenę za noc i opis.',
                  ),
                  const SizedBox(height: 20),
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: _RoomForm(
                        repository: repository,
                        prices: prices,
                        numbers: numbers,
                        original: room,
                      ),
                    ),
                  ),
                  if (room != null) ...[
                    const SizedBox(height: 16),
                    RoomCalendar(
                      room: room,
                      repository: repository,
                      updates: updates,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String? validateRoomValue(String? text, {bool Function(int)? isTaken}) {
  final value = int.tryParse(text ?? '', radix: 10);
  if (value == null || value <= 0) return 'Podaj dodatnią liczbę całkowitą.';
  if (value > 9999) return 'Numer pokoju może mieć najwyżej 4 cyfry.';
  if (isTaken != null && isTaken(value)) return 'Ten numer jest już zajęty.';
  return null;
}

num? parseRoomPrice(String? input) {
  final text = (input ?? '').trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) return null;
  final price = num.tryParse(text);
  return price != null && price >= 1 && price <= 100000 ? price : null;
}

String? validateDescription(
  String? value, {
  required bool requiredDescription,
}) {
  final description = value?.trim() ?? '';
  if (requiredDescription && description.isEmpty) return 'Podaj opis pokoju.';
  if (description.length > 200) return 'Opis może mieć najwyżej 200 znaków.';
  return null;
}

class _RoomForm extends StatefulWidget {
  const _RoomForm({
    required this.repository,
    required this.prices,
    required this.numbers,
    required this.original,
  });

  final AdminRoomsRepository repository;
  final PriceFormat prices;
  final Set<int> numbers;
  final Room? original;

  @override
  State<_RoomForm> createState() => _RoomFormState();
}

class _RoomFormState extends State<_RoomForm> {
  final form = GlobalKey<FormState>();
  late RoomType type = widget.original?.type ?? RoomType.single;
  late int number;
  late num price;
  late num? previewPrice = widget.original?.price;
  bool saving = false;
  String? error;
  String description = '';

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final result = await widget.repository.save(
        Room(number, type, price, description),
        original: widget.original,
      );
      if (mounted) Navigator.pop(context, result);
    } on HotelException catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.original;
    final showPreview = widget.prices.currency != Currency.pln;
    return PopScope(
      canPop: !saving,
      child: AbsorbPointer(
        absorbing: saving,
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              TextFormField(
                initialValue: room?.number.toString(),
                readOnly: room != null,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Numer pokoju',
                  suffixIcon: room == null
                      ? null
                      : const Icon(Icons.lock_outline),
                  border: const OutlineInputBorder(),
                  errorMaxLines: 2,
                ),
                validator: (value) => validateRoomValue(
                  value,
                  isTaken: room == null ? widget.numbers.contains : null,
                ),
                onSaved: (v) => number = int.parse(v!, radix: 10),
              ),
              DropdownButtonFormField<RoomType>(
                initialValue: type,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Typ pokoju',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final option in RoomType.values)
                    DropdownMenuItem(value: option, child: Text(option.label)),
                ],
                onChanged: (v) => type = v!,
              ),
              TextFormField(
                initialValue: room?.price.toString().replaceAll('.', ','),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Cena za noc (zł)',
                  helperText: showPreview && previewPrice != null
                      ? 'Około ${widget.prices.format(previewPrice!)}'
                      : null,
                  border: const OutlineInputBorder(),
                  errorMaxLines: 2,
                ),
                onChanged: showPreview
                    ? (v) => setState(() => previewPrice = parseRoomPrice(v))
                    : null,
                validator: (v) => parseRoomPrice(v) == null
                    ? 'Podaj cenę od 1 do 100 000 zł z dokładnością do grosza.'
                    : null,
                onSaved: (v) => price = parseRoomPrice(v!)!,
              ),
              TextFormField(
                initialValue: room?.description,
                validator: (v) => validateDescription(
                  v,
                  requiredDescription: widget.repository.requiresDescription,
                ),
                decoration: InputDecoration(
                  labelText: 'Opis',
                  hintText: 'Np. balkon z widokiem na góry',
                  helperText: widget.repository.requiresDescription
                      ? 'Wymagany opis do 200 znaków'
                      : 'Pole opcjonalne',
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
                maxLines: 3,
                onSaved: (v) => description = v!.trim(),
              ),
              if (saving) const LinearProgressIndicator(),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  TextButton(
                    onPressed: saving ? null : () => Navigator.pop(context),
                    child: const Text('Anuluj'),
                  ),
                  FilledButton.icon(
                    onPressed: saving ? null : submit,
                    icon: const Icon(Icons.check),
                    label: const Text('Zapisz'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
