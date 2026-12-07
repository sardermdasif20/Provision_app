part of 'main.dart';

class _Insights extends StatelessWidget {
  const _Insights({required this.data, required this.currency});

  final LocalData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final current = monthEntries(data.rows('ledger'), monthKey(DateTime.now()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageTitle(
          'PERSONAL ECONOMICS',
          'Prices & projections',
          'Compare recorded prices and explore how your savings could change.',
        ),
        const SizedBox(height: 27),
        _PriceHistory(data: data, currency: currency),
        gap,
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          title: const Text('Manage price observations'),
          subtitle: const Text('Add or update prices and stores.'),
          initiallyExpanded: data.rows('prices').isEmpty,
          maintainState: true,
          expansionAnimationStyle: AnimationStyle(duration: _motion(context)),
          children: [_PriceRecords(data: data, currency: currency)],
        ),
        const SizedBox(height: 30),
        const Divider(height: 1),
        const SizedBox(height: 22),
        ResponsiveColumns(
          _BasketComparison(currency: currency),
          _SavingsModel(currency: currency, surplus: netCashFlow(current)),
          left: 5,
          right: 7,
          breakpoint: 750,
        ),
      ],
    );
  }
}

class _PriceRecords extends StatelessWidget {
  const _PriceRecords({required this.data, required this.currency});

  final LocalData data;
  final String currency;

  @override
  Widget build(BuildContext context) => CollectionView(
    data: data,
    table: 'prices',
    singular: 'price',
    filter: 'shop',
    icon: Icons.local_offer_outlined,
    initial: {'date': today()},
    fields: const [
      Field('title', 'Product and unit'),
      Field('shop', 'Store'),
      Field('amount', 'Price in RON', number: true, min: .01, max: 100000000),
      Field('date', 'Observed on', date: true),
    ],
    subtitle: (row) => '${s(row, 'shop')} · ${_dateLabel(s(row, 'date'), _dayTitle)}',
    badge: (row) => money(n(row, 'amount'), currency),
  );
}

class _PriceHistory extends StatefulWidget {
  const _PriceHistory({required this.data, required this.currency});

  final LocalData data;
  final String currency;

  @override
  State<_PriceHistory> createState() => _PriceHistoryState();
}

class _PriceHistoryState extends State<_PriceHistory> {
  String? product, shop;

  @override
  Widget build(BuildContext context) {
    final rows = widget.data.rows('prices');
    final products = rows.map((row) => s(row, 'title')).toSet().toList()..sort();
    final selected = products.contains(product) ? product : products.firstOrNull;
    final observations = rows.where((row) => row['title'] == selected).toList()
      ..sort((a, b) {
        final date = s(a, 'date').compareTo(s(b, 'date'));
        return date == 0 ? s(a, 'id').compareTo(s(b, 'id')) : date;
      });
    final latest = {
      for (final row in observations) s(row, 'shop'): row,
    }.values.toList()..sort((a, b) => n(a, 'amount').compareTo(n(b, 'amount')));
    final shops = latest.map((row) => s(row, 'shop')).toList()..sort();
    final activeShop = shops.contains(shop) ? shop : null;
    final visible = activeShop == null
        ? observations
        : observations.where((row) => row['shop'] == activeShop).toList();
    final currency = widget.currency;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Price watch', description: 'Compare the same product and unit across stores.'),
        smallGap,
        if (selected == null)
          const EmptyNotice(
            'No price observations',
            'Add a price below to start tracking a product.',
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _OptionsMenu<String>(
                label: selected,
                icon: Icons.local_offer_outlined,
                selected: selected,
                onSelected: (value) => setState(() {
                  product = value;
                  shop = null;
                }),
                entries: {for (final item in products) item: item},
              ),
              if (shops.length > 1)
                _OptionsMenu<String>(
                  label: activeShop ?? 'All stores',
                  icon: Icons.storefront_outlined,
                  selected: activeShop ?? '',
                  onSelected: (value) => setState(() => shop = value.isEmpty ? null : value),
                  entries: {'': 'All stores', for (final item in shops) item: item},
                ),
            ],
          ),
          gap,
          ResponsiveColumns(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(height: 1),
                const SizedBox(height: 10),
                Text('Recorded prices', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 3),
                Text(
                  'Points are evenly spaced in date order.',
                  style: TextStyle(color: muted(context), fontSize: 13),
                ),
                const SizedBox(height: 12),
                Trend(
                  [for (final row in visible) n(row, 'amount')],
                  key: ValueKey((selected, activeShop)),
                  color: accent(context),
                  label: 'Price history for $selected',
                  pointLabels: [
                    for (final row in visible)
                      '${_dateLabel(s(row, 'date'), _dayTitle)} · ${s(row, 'shop')}',
                  ],
                  formatValue: (value) => money(value, currency),
                  height: 147,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(height: 1),
                const SizedBox(height: 10),
                Text('Latest by store', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 3),
                Text(
                  'Lowest recorded price first. Observation dates may differ.',
                  style: TextStyle(color: muted(context), fontSize: 13),
                ),
                smallGap,
                for (final (index, row) in latest.indexed) ...[
                  const Divider(height: 1),
                  _Definition(
                    '${s(row, 'shop')}\n${_dateLabel(s(row, 'date'), _dayTitle)}',
                    money(n(row, 'amount'), currency),
                    color: index == 0 ? accent(context) : null,
                  ),
                ],
                const Divider(height: 1),
              ],
            ),
            left: 7,
            right: 5,
            breakpoint: 650,
          ),
        ],
      ],
    );
  }
}

class _BasketComparison extends StatefulWidget {
  const _BasketComparison({required this.currency});

  final String currency;

  @override
  State<_BasketComparison> createState() => _BasketComparisonState();
}

class _BasketComparisonState extends State<_BasketComparison> {
  double before = 300, after = 324;
  bool edited = false;

  Future<void> edit() async {
    final result = await editFields(
      context,
      'Compare a fixed basket',
      const [
        Field('before', 'Earlier cost in RON', number: true, min: .01, max: 100000000),
        Field('after', 'Current cost in RON', number: true, min: 0, max: 100000000),
      ],
      {'before': '$before', 'after': '$after'},
    );
    if (result == null || !mounted) return;
    setState(() {
      before = n(result, 'before');
      after = n(result, 'after');
      edited = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final maxCost = math.max(before, after);
    final currency = widget.currency;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          'Purchasing power',
          description: 'Compare what the same basket of goods cost at two points in time.',
        ),
        gap,
        Kicker(edited ? 'CHANGE IN BASKET COST' : 'EXAMPLE BASKET'),
        smallGap,
        _Figure(
          purchasingInflation(before, after),
          (value) => '${value > 0 ? '+' : ''}${value.toStringAsFixed(2)}%',
          size: 38,
        ),
        const SizedBox(height: 12),
        _Definition('Earlier cost', money(before, currency)),
        _Allocation(before / maxCost, label: 'Earlier cost as a share of the larger basket cost'),
        smallGap,
        _Definition('Current cost', money(after, currency)),
        _Allocation(after / maxCost, label: 'Current cost as a share of the larger basket cost'),
        gap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(onPressed: edit, child: const Text('Edit basket costs')),
        ),
      ],
    );
  }
}

class _SavingsModel extends StatefulWidget {
  const _SavingsModel({required this.currency, required this.surplus});

  final String currency;
  final double surplus;

  @override
  State<_SavingsModel> createState() => _SavingsModelState();
}

class _SavingsModelState extends State<_SavingsModel> {
  double opening = 4300, adjustment = 0, annual = 3;
  int duration = 12;

  Future<void> edit() async {
    final result = await editFields(
      context,
      'Savings assumptions',
      const [
        Field('opening', 'Opening reserve in RON', number: true, min: 0, max: 100000000),
        Field('change', 'Change to monthly surplus in RON', number: true, min: -10000000, max: 10000000),
        Field('months', 'Months', number: true, integer: true, min: 1, max: 120),
        Field('annual', 'Nominal annual rate (%)', number: true, min: -99, max: 100),
      ],
      {'opening': '$opening', 'change': '$adjustment', 'months': '$duration', 'annual': '$annual'},
    );
    if (result == null || !mounted) return;
    setState(() {
      opening = n(result, 'opening');
      adjustment = n(result, 'change');
      duration = n(result, 'months').toInt();
      annual = n(result, 'annual');
    });
  }

  @override
  Widget build(BuildContext context) {
    final currency = widget.currency;
    final monthly = widget.surplus + adjustment;
    double estimate(int months) => savingsForecast(opening, monthly, months, annual);
    final forecast = estimate(duration);
    final points = List<int>.generate(duration + 1, (month) => month);
    return Panel(
      radius: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
            'Savings scenario',
            description: 'Estimate an end balance from a fixed monthly contribution.',
          ),
          gap,
          Kicker('ESTIMATED BALANCE AT $duration MONTHS'),
          smallGap,
          _Figure(forecast, (value) => money(value, currency), size: 39),
          const SizedBox(height: 12),
          Text('Time horizon · $duration months', style: Theme.of(context).textTheme.titleMedium),
          Slider(
            min: 1,
            max: 120,
            divisions: 119,
            value: duration.toDouble(),
            label: '$duration months',
            semanticFormatterCallback: (value) => '${value.round()} months',
            onChanged: (value) => setState(() => duration = value.round()),
          ),
          Trend(
            points.map(estimate).toList(),
            color: accent(context),
            label: 'Projected savings balance',
            pointLabels: [for (final month in points) month == 0 ? 'Opening balance' : 'Month $month'],
            formatValue: (value) => money(value, currency),
            height: 110,
          ),
          const Divider(height: 1),
          _Definition('Opening balance', money(opening, currency)),
          _Definition('This month’s net cash flow', money(widget.surplus, currency)),
          _Definition('Monthly adjustment', _signedCash(adjustment, currency)),
          _Definition('Modeled monthly contribution', money(monthly, currency)),
          _Definition('Nominal annual rate', '${annual.toStringAsFixed(2)}%'),
          gap,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(onPressed: edit, child: const Text('Edit assumptions')),
          ),
          smallGap,
          Text(
            'Contributions occur at month-end and interest compounds monthly. Fees, taxes and rate changes are excluded.',
            style: TextStyle(color: muted(context), fontSize: 12),
          ),
        ],
      ),
    );
  }
}
