part of 'main.dart';

class _LedgerScope {
  const _LedgerScope(this.month, this.category);

  final String month;
  final String? category;
}

enum _LedgerOrder { newest, oldest, description, amount }
enum _LedgerFile { importCsv, pasteCsv, receipt, exportCsv }

class _Ledger extends StatefulWidget {
  const _Ledger({required this.data, required this.currency, this.scope});

  final LocalData data;
  final String currency;
  final ValueNotifier<_LedgerScope?>? scope;

  @override
  State<_Ledger> createState() => _LedgerState();
}

class _LedgerState extends State<_Ledger> {
  final search = TextEditingController();
  String category = '', month = '', kind = '';
  _LedgerOrder order = _LedgerOrder.newest;
  int limit = 30;
  bool working = false;

  @override
  void initState() {
    super.initState();
    widget.scope?.addListener(_applyScope);
    _applyScope();
  }

  @override
  void didUpdateWidget(covariant _Ledger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scope != oldWidget.scope) {
      oldWidget.scope?.removeListener(_applyScope);
      widget.scope?.addListener(_applyScope);
      _applyScope();
    }
  }

  void _applyScope() {
    final scope = widget.scope?.value;
    if (scope == null) return;
    setState(() {
      search.clear();
      month = scope.month;
      category = scope.category ?? '';
      kind = scope.category == null ? '' : 'Expense';
      order = _LedgerOrder.newest;
      limit = 30;
    });
  }

  @override
  void dispose() {
    widget.scope?.removeListener(_applyScope);
    search.dispose();
    super.dispose();
  }

  void update(VoidCallback change) => setState(() {
    change();
    limit = 30;
  });

  Future<void> handleFile(_LedgerFile action) async {
    if (working) return;
    setState(() => working = true);
    try {
      switch (action) {
        case _LedgerFile.importCsv:
          await importCsv(file: true);
        case _LedgerFile.pasteCsv:
          await importCsv(file: false);
        case _LedgerFile.receipt:
          await importReceipt();
        case _LedgerFile.exportCsv:
          await exportText(
            context,
            'provision-ledger.csv',
            encodeCsv(widget.data.rows('ledger')),
            'text/csv',
          );
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> importCsv({required bool file}) => perform(context, () async {
    final String? contents;
    if (file) {
      final picked = await upload('.csv,text/csv');
      contents = picked == null ? null : _readImportedText(picked.bytes);
    } else {
      final pasted = await editFields(context, 'Paste transactions', const [
        Field('text', 'CSV content', lines: 8, hint: 'title,kind,category,amount,currency,date'),
      ]);
      contents = pasted?['text'];
    }
    if (contents == null || !mounted) return;
    final rows = decodeCsv(contents);
    if (rows.isEmpty) throw const FormatException('The CSV contains no transactions.');

    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Import ${rows.length} ${rows.length == 1 ? 'transaction' : 'transactions'}?'),
        content: const Text('The import adds each row to your ledger.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    await widget.data.putAll('ledger', rows);
    if (mounted) message(context, 'Imported ${rows.length} ${rows.length == 1 ? 'transaction' : 'transactions'}.');
  });

  Future<void> importReceipt() => perform(context, () async {
    final file = await upload('.txt,text/plain');
    if (file == null || !mounted) return;
    final draft = receiptDraft(_readImportedText(file.bytes));
    await _editTransaction(context, widget.data, widget.currency, entry: draft, receipt: true);
  });

  String _readImportedText(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      throw const FormatException('Save the file as UTF-8 text and try again.');
    }
  }

  void clear() => update(() {
    search.clear();
    month = '';
    kind = '';
    category = '';
  });

  @override
  Widget build(BuildContext context) {
    final records = widget.data.rows('ledger');
    final currency = widget.currency;
    final query = search.text.trim().toLowerCase();
    final months = <String>{if (month.isNotEmpty) month};
    final categoriesInUse = <String>{if (category.isNotEmpty) category};
    final shown = <Record>[];
    for (final entry in records) {
      final date = s(entry, 'date');
      final period = date.length >= 7 ? date.substring(0, 7) : '';
      final name = s(entry, 'category').isEmpty ? 'Other' : s(entry, 'category');
      if (period.isNotEmpty) months.add(period);
      categoriesInUse.add(name);
      if ((month.isEmpty || month == period) &&
          (category.isEmpty || category == name) &&
          (kind.isEmpty || entry['kind'] == kind) &&
          (query.isEmpty || entry.entries.any(
            (item) => item.key != 'id' && item.value.toLowerCase().contains(query),
          ))) {
        shown.add(entry);
      }
    }
    final monthOptions = months.toList()..sort((a, b) => b.compareTo(a));
    final categoryOptions = categoriesInUse.toList()..sort();
    shown.sort((a, b) {
      final date = s(b, 'date').compareTo(s(a, 'date'));
      final primary = switch (order) {
        _LedgerOrder.newest => date,
        _LedgerOrder.oldest => -date,
        _LedgerOrder.description => s(a, 'title').toLowerCase().compareTo(s(b, 'title').toLowerCase()),
        _LedgerOrder.amount => inRon(b).compareTo(inRon(a)),
      };
      if (primary != 0) return primary;
      return date != 0 ? date : s(b, 'id').compareTo(s(a, 'id'));
    });
    final chronological = order == _LedgerOrder.newest || order == _LedgerOrder.oldest;
    final filtered = query.isNotEmpty || category.isNotEmpty || month.isNotEmpty || kind.isNotEmpty;
    final balance = netCashFlow(shown);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(
          'LEDGER',
          'Transactions',
          'Browse income and expenses, or import records from a file.',
          action: _RecordButton(
            onPressed: () => _editTransaction(context, widget.data, currency),
          ),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 9,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _OptionsMenu<_LedgerFile>(
              label: working ? 'Working…' : 'Import & export',
              icon: Icons.import_export,
              enabled: !working,
              onSelected: handleFile,
              entries: const {
                _LedgerFile.importCsv: 'Import CSV file',
                _LedgerFile.pasteCsv: 'Paste CSV',
                _LedgerFile.receipt: 'Import receipt text',
                _LedgerFile.exportCsv: 'Export full ledger CSV',
              },
            ),
            _OptionsMenu<String>(
              label: 'Display: $currency',
              icon: Icons.currency_exchange,
              selected: currency,
              onSelected: (value) => perform(context, () => widget.data.set('currency', value)),
              entries: {for (final code in currencies) code: code},
            ),
          ],
        ),
        smallGap,
        if (working) ...[
          LinearProgressIndicator(
            value: MediaQuery.disableAnimationsOf(context) ? 0 : null,
            semanticsLabel: 'Processing file operation',
          ),
          smallGap,
        ],
        Text(
          'Display rates are fixed: EUR 1 = RON 5.00 and USD 1 = RON 4.65.',
          style: TextStyle(color: muted(context), fontSize: 13),
        ),
        const SizedBox(height: 22),
        TextField(
          controller: search,
          textInputAction: TextInputAction.search,
          onChanged: (_) => update(() {}),
          decoration: InputDecoration(
            labelText: 'Search transactions',
            hintText: 'Description, category or date',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () => update(search.clear),
                    icon: const Icon(Icons.close, size: 19),
                  ),
          ),
        ),
        smallGap,
        Wrap(
          spacing: 7,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _OptionsMenu<String>(
              label: month.isEmpty ? 'All months' : _monthLabel(month),
              icon: Icons.calendar_today_outlined,
              selected: month,
              onSelected: (value) => update(() => month = value),
              entries: {
                '': 'All months',
                for (final option in monthOptions) option: _monthLabel(option),
              },
            ),
            _OptionsMenu<String>(
              label: category.isEmpty ? 'All categories' : category,
              icon: Icons.filter_list,
              selected: category,
              onSelected: (value) => update(() => category = value),
              entries: {'': 'All categories', for (final name in categoryOptions) name: name},
            ),
            _OptionsMenu<String>(
              label: kind.isEmpty ? 'Income & expenses' : kind,
              icon: Icons.swap_vert,
              selected: kind,
              onSelected: (value) => update(() => kind = value),
              entries: const {'': 'Income & expenses', 'Income': 'Income', 'Expense': 'Expenses'},
            ),
            _OptionsMenu<_LedgerOrder>(
              label: switch (order) {
                _LedgerOrder.newest => 'Newest first',
                _LedgerOrder.oldest => 'Oldest first',
                _LedgerOrder.description => 'Description A–Z',
                _LedgerOrder.amount => 'Largest amount',
              },
              icon: Icons.sort_rounded,
              selected: order,
              onSelected: (value) => update(() => order = value),
              entries: const {
                _LedgerOrder.newest: 'Newest first',
                _LedgerOrder.oldest: 'Oldest first',
                _LedgerOrder.description: 'Description A–Z',
                _LedgerOrder.amount: 'Largest amount',
              },
            ),
            if (filtered) TextButton(onPressed: clear, child: const Text('Clear filters')),
          ],
        ),
        gap,
        if (shown.isEmpty)
          EmptyNotice(
            records.isEmpty ? 'Your ledger is empty' : 'No matching transactions',
            records.isEmpty
                ? 'Record a transaction or import a CSV to get started.'
                : 'Try a different search, date range or category.',
          )
        else ...[
          AnimatedSwitcher(
            duration: _motion(context, 140),
            layoutBuilder: (active, _) => active ?? const SizedBox.shrink(),
            child: KeyedSubtree(
              key: ValueKey((shown.length, balance, currency)),
              child: _Definition(
                '${shown.length} ${shown.length == 1 ? 'transaction' : 'transactions'}',
                '${_signedCash(balance, currency)} net',
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, space) {
              final table = space.maxWidth >= 740 &&
                  MediaQuery.textScalerOf(context).scale(14) < 19;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (table) const _LedgerTableHeading(),
                  for (final (index, entry) in shown.take(limit).indexed) ...[
                    if (!table &&
                        chronological &&
                        (index == 0 || shown[index - 1]['date'] != entry['date']))
                      _DayHeading(entry: entry),
                    const Divider(height: 1),
                    _TransactionRow(
                      entry: entry,
                      currency: currency,
                      showDate: !chronological,
                      table: table,
                      onEdit: () => _editTransaction(context, widget.data, currency, entry: entry),
                      onDelete: () => deleteRecord(
                        context,
                        title: s(entry, 'title'),
                        remove: () => widget.data.remove('ledger', s(entry, 'id')),
                      ),
                    ),
                  ],
                  const Divider(height: 1),
                ],
              );
            },
          ),
          if (shown.length > limit)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => limit += 30),
                child: Text('Show more (${shown.length - limit})'),
              ),
            ),
        ],
      ],
    );
  }
}

class _DayHeading extends StatelessWidget {
  const _DayHeading({required this.entry});

  final Record entry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
    child: Semantics(
      header: true,
      child: Text(
        _dateLabel(s(entry, 'date'), _dayGroup),
        style: TextStyle(
          color: muted(context),
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    ),
  );
}

class _LedgerTableHeading extends StatelessWidget {
  const _LedgerTableHeading();

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          Expanded(
            child: DefaultTextStyle.merge(
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              child: const _LedgerCells(
                title: Text('Description'),
                category: Text('Category'),
                date: Text('Date'),
                amount: Text('Amount', textAlign: TextAlign.end),
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    ),
  );
}

class _LedgerCells extends StatelessWidget {
  const _LedgerCells({
    required this.title,
    required this.category,
    required this.date,
    required this.amount,
  });

  final Widget title, category, date, amount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    child: Row(
      children: [
        Expanded(flex: 5, child: title),
        const SizedBox(width: 16),
        Expanded(flex: 2, child: category),
        const SizedBox(width: 16),
        Expanded(flex: 2, child: date),
        const SizedBox(width: 16),
        Expanded(flex: 3, child: amount),
      ],
    ),
  );
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({
    required this.entry,
    required this.currency,
    required this.showDate,
    required this.onEdit,
    this.onDelete,
    this.table = false,
  });

  final Record entry;
  final String currency;
  final bool showDate, table;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final incoming = income(entry);
    final rawCurrency = s(entry, 'currency');
    final figures = Text(
      '${incoming ? '+' : '−'}${money(inRon(entry), currency)}',
      textAlign: TextAlign.end,
      style: TextStyle(
        color: incoming ? accent(context) : null,
        fontWeight: FontWeight.w700,
        fontFeatures: _figures,
      ),
    );
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onEdit,
            child: table
                ? _LedgerCells(
                    title: Text(s(entry, 'title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    category: Text(s(entry, 'category')),
                    date: Text(_dateLabel(s(entry, 'date'), _dayTitle)),
                    amount: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        figures,
                        if (currencies.contains(rawCurrency) && rawCurrency != currency)
                          Text(
                            money(inRon(entry), rawCurrency),
                            textAlign: TextAlign.end,
                            style: TextStyle(color: muted(context), fontSize: 12),
                          ),
                      ],
                    ),
                  )
                : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 1),
                  child: LayoutBuilder(
                    builder: (context, space) {
                      final inline = space.maxWidth >= 325 &&
                          MediaQuery.textScalerOf(context).scale(14) < 21;
                      final title = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s(entry, 'title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 3),
                          Text(
                            [
                              s(entry, 'category'),
                              if (showDate) _dateLabel(s(entry, 'date'), _dayTitle),
                              if (currencies.contains(rawCurrency) && rawCurrency != currency)
                                money(inRon(entry), rawCurrency),
                            ].where((part) => part.isNotEmpty).join(' · '),
                            style: TextStyle(color: muted(context), fontSize: 13),
                          ),
                        ],
                      );
                      return Row(
                        children: [
                          Icon(
                            incoming ? Icons.south_west : Icons.north_east,
                            size: 18,
                            color: incoming ? accent(context) : muted(context),
                            semanticLabel: incoming ? 'Income' : 'Expense',
                          ),
                          const SizedBox(width: 10),
                          if (inline) ...[
                            Expanded(child: title),
                            const SizedBox(width: 10),
                            Flexible(child: figures),
                          ] else
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [title, const SizedBox(height: 4), figures],
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
          ),
        ),
        if (onDelete != null)
          SizedBox(
            width: 48,
            child: PopupMenuButton<String>(
              tooltip: 'Actions for ${s(entry, 'title')}',
              onSelected: (action) => action == 'edit' ? onEdit() : onDelete!(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ),
      ],
    );
  }
}
