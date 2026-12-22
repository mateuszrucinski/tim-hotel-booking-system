import 'package:material_ui/material_ui.dart';

import '../../data/nbp_exchange_rates.dart';
import 'price_format.dart';

class CurrencyMenu extends StatefulWidget {
  const CurrencyMenu({
    super.key,
    required this.prices,
    required this.rates,
    required this.onChanged,
  });

  final PriceFormat prices;
  final NbpExchangeRates rates;
  final ValueChanged<PriceFormat> onChanged;

  @override
  State<CurrencyMenu> createState() => _CurrencyMenuState();
}

class _CurrencyMenuState extends State<CurrencyMenu> {
  bool loading = false;

  Future<void> select(Currency currency) async {
    if (loading) return;
    setState(() => loading = true);
    try {
      final prices = await widget.rates.forCurrency(currency);
      if (mounted) widget.onChanged(prices);
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            content: Text('Nie udało się pobrać kursu ${currency.code} z NBP.'),
            action: SnackBarAction(
              label: 'Ponów',
              onPressed: () {
                if (mounted) select(currency);
              },
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prices = widget.prices;
    final date = prices.date;
    final theme = Theme.of(context);
    return PopupMenuButton<Currency>(
      tooltip: 'Waluta cen',
      position: PopupMenuPosition.under,
      enabled: !loading,
      onSelected: select,
      itemBuilder: (context) => [
        for (final currency in Currency.values)
          CheckedPopupMenuItem(
            value: currency,
            checked: currency == prices.currency,
            child: Text('${currency.code} · ${currency.label}'),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          enabled: false,
          child: Text(
            [
              if (date == null)
                'Kursy średnie NBP'
              else ...[
                'Kurs NBP z ${MaterialLocalizations.of(context).formatCompactDate(date)}',
                '1 ${prices.currency.code} = ${prices.plnPerUnit.toStringAsFixed(4).replaceAll('.', ',')} zł',
              ],
              'Rozliczenie w PLN',
            ].join('\n'),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              prices.currency.code,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(4),
                child: SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            else
              const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }
}
