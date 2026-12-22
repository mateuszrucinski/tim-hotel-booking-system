import 'package:material_ui/material_ui.dart';

import '../../data/local/saved_searches.dart';
import '../currency/price_format.dart';
import '../load_error.dart';

class SearchNameDialog extends StatefulWidget {
  const SearchNameDialog({super.key, this.original});
  final String? original;

  @override
  State<SearchNameDialog> createState() => _SearchNameDialogState();
}

class _SearchNameDialogState extends State<SearchNameDialog> {
  late String name = widget.original ?? '';

  void submit() {
    if (name.trim().isNotEmpty) Navigator.pop(context, name.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.original == null ? 'Zapisz wyszukiwanie' : 'Zapisz zmiany',
    ),
    scrollable: true,
    content: TextFormField(
      initialValue: name,
      maxLength: 60,
      autofocus: true,
      decoration: const InputDecoration(
        labelText: 'Nazwa wyszukiwania',
        hintText: 'Np. Weekend w górach',
      ),
      onChanged: (value) => setState(() => name = value),
      onFieldSubmitted: (_) => submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Anuluj'),
      ),
      FilledButton(
        onPressed: name.trim().isEmpty ? null : submit,
        child: const Text('Zapisz'),
      ),
    ],
  );
}

typedef SearchChoice = ({SavedSearch search, bool edit});

class SavedSearchDialog extends StatefulWidget {
  const SavedSearchDialog(this.repository, this.prices, {super.key});
  final SavedSearches repository;
  final PriceFormat prices;

  @override
  State<SavedSearchDialog> createState() => _SavedSearchDialogState();
}

class _SavedSearchDialogState extends State<SavedSearchDialog> {
  Future<List<SavedSearch>>? entries;
  bool deleting = false;
  bool failed = false;

  void reload() => setState(() {
    entries = null;
    failed = false;
  });

  Future<void> remove(SavedSearch entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Usunąć wyszukiwanie?'),
        content: Text(entry.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Usuń'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => deleting = true);
    try {
      await widget.repository.remove(entry.id!);
      if (mounted) reload();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
    title: const Text('Zapisane wyszukiwania'),
    scrollable: true,
    content: SizedBox(
      width: 460,
      child: FutureBuilder<List<SavedSearch>>(
        future: entries ??= widget.repository.list(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (snapshot.hasError) return LoadError(snapshot.error!, reload);
          if (snapshot.requireData.isEmpty) {
            return const Text('Nie masz zapisanych wyszukiwań.');
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (deleting) const LinearProgressIndicator(),
              if (failed) const Text('Nie udało się usunąć wyszukiwania.'),
              for (final entry in snapshot.requireData) tile(entry),
            ],
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Zamknij'),
      ),
    ],
  );

  Widget tile(SavedSearch entry) {
    final date = MaterialLocalizations.of(context).formatCompactDate;
    final price = entry.max == null
        ? 'od ${widget.prices.format(entry.min)}'
        : widget.prices.range(entry.min, entry.max!);
    void choose(bool edit) =>
        Navigator.pop(context, (search: entry, edit: edit));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Text(entry.name, style: Theme.of(context).textTheme.titleMedium),
        Text('${date(entry.stay.start)} – ${date(entry.stay.end)}'),
        Text('${entry.type?.label ?? "Wszystkie typy"} · $price / noc'),
        if (entry.expired(DateTime.now())) const Text('Wybierz nowy termin'),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              onPressed: deleting ? null : () => choose(false),
              child: const Text('Wyszukaj'),
            ),
            IconButton(
              tooltip: 'Edytuj ${entry.name}',
              onPressed: deleting ? null : () => choose(true),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Usuń ${entry.name}',
              onPressed: deleting ? null : () => remove(entry),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ],
    );
  }
}
