import 'package:material_ui/material_ui.dart';

import '../data/hotel_api.dart';

class LoadError extends StatelessWidget {
  const LoadError(this.error, this.retry, {super.key});
  final Object error;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          error is HotelException
              ? error.toString()
              : 'Nie udało się pobrać danych.',
          textAlign: TextAlign.center,
        ),
        TextButton(onPressed: retry, child: const Text('Spróbuj ponownie')),
      ],
    ),
  );
}
