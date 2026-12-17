import 'package:material_ui/material_ui.dart';

import '../rooms/catalog.dart';

class RoomFormScreen extends StatelessWidget {
  const RoomFormScreen({super.key, required this.catalog, this.original});

  final RoomCatalog catalog;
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
                      child: _RoomForm(catalog: catalog, original: room),
                    ),
                  ),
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
  if (isTaken != null && isTaken(value)) return 'Ten numer jest już zajęty.';
  return null;
}

class _RoomForm extends StatefulWidget {
  const _RoomForm({required this.catalog, required this.original});

  final RoomCatalog catalog;
  final Room? original;

  @override
  State<_RoomForm> createState() => _RoomFormState();
}

class _RoomFormState extends State<_RoomForm> {
  final form = GlobalKey<FormState>();
  late RoomType type = widget.original?.type ?? RoomType.single;
  late int number, price;
  String description = '';

  void submit() {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    Navigator.pop(context, Room(number, type, price, description));
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.original;
    return Form(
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
              suffixIcon: room == null ? null : const Icon(Icons.lock_outline),
              border: const OutlineInputBorder(),
              errorMaxLines: 2,
            ),
            validator: (value) => validateRoomValue(
              value,
              isTaken: room == null ? widget.catalog.hasNumber : null,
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
            initialValue: room?.price.toString(),
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Cena za noc (zł)',
              border: OutlineInputBorder(),
              errorMaxLines: 2,
            ),
            validator: validateRoomValue,
            onSaved: (v) => price = int.parse(v!, radix: 10),
          ),
          TextFormField(
            initialValue: room?.description,
            decoration: const InputDecoration(
              labelText: 'Opis',
              hintText: 'Np. balkon z widokiem na góry',
              helperText: 'Pole opcjonalne',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
            onSaved: (v) => description = v!.trim(),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Anuluj'),
              ),
              FilledButton.icon(
                onPressed: submit,
                icon: const Icon(Icons.check),
                label: const Text('Zapisz'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
