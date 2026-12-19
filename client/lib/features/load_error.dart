import 'package:material_ui/material_ui.dart';

import '../data/guest_repository.dart';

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
          error is GuestException
              ? error.toString()
              : 'Nie udało się pobrać danych.',
          textAlign: TextAlign.center,
        ),
        TextButton(onPressed: retry, child: const Text('Spróbuj ponownie')),
      ],
    ),
  );
}
