part of 'main.dart';

typedef _OpenLedger = void Function(String month, {String? category});

class _Briefing extends StatefulWidget {
  const _Briefing({
    required this.data,
    required this.currency,
    required this.openPlans,
    required this.openLedger,
  });

  final LocalData data;
  final String currency;
  final VoidCallback openPlans;
  final _OpenLedger openLedger;

  @override
  State<_Briefing> createState() => _BriefingState();
}

class _BriefingState extends State<_Briefing> {
  DateTime? selectedMonth;
  int history = 6;
  String? expandedCategory;

  @override
  Widget build(BuildContext context) {
    final currentMonth = _todayMonth();
    final period = selectedMonth ?? currentMonth;
    final month = monthKey(period);
    final current = period == currentMonth;
    final currency = widget.currency;
    final ledger = widget.data.rows('ledger');
    final byMonth = <String, List<Record>>{};
    final available = <DateTime>{currentMonth};
    var first = _shiftMonth(currentMonth, -11);
    for (final entry in ledger) {
      final date = DateTime.tryParse(s(entry, 'date'));
      if (date == null) continue;
      final atMonth = DateTime(date.year, date.month);
      byMonth.putIfAbsent(monthKey(atMonth), () => []).add(entry);
      if (!atMonth.isAfter(currentMonth)) available.add(atMonth);
      if (atMonth.isBefore(first)) first = atMonth;
    }
    final entries = byMonth[month] ?? const <Record>[];
    final previous = byMonth[monthKey(_shiftMonth(period, -1))];
    final earned = total(entries.where(income));
    final spent = total(entries.where((entry) => !income(entry)));
    final net = earned - spent;
    final breakdown = spendingByCategory(entries);
    final recent = [...entries]
      ..sort((a, b) => s(b, 'date').compareTo(s(a, 'date')));
    final months = [
      for (var i = 1 - history; i <= 0; i++) _shiftMonth(period, i),
    ];
    final amounts = [
      for (final date in months)
        netCashFlow(byMonth[monthKey(date)] ?? const <Record>[]),
    ];

    void selectMonth(int delta) {
      setState(() {
        selectedMonth = _shiftMonth(period, delta);
        expandedCategory = null;
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(
          'MONTHLY BRIEFING',
          _monthTitle.format(period),
          '${entries.length} ${entries.length == 1 ? 'transaction' : 'transactions'} · $currency display currency',
          action: _RecordButton(
            onPressed: () => _editTransaction(
              context,
              widget.data,
              currency,
              date: current ? today() : isoDay(period),
            ),
          ),
        ),
        const SizedBox(height: 18),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Previous month',
                      onPressed: first.isBefore(period) ? () => selectMonth(-1) : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    PopupMenuButton<DateTime>(
                      tooltip: 'Choose a month',
                      icon: const Icon(Icons.calendar_today_outlined, size: 19),
                      initialValue: period,
                      onSelected: (date) {
                        setState(() {
                          selectedMonth = date == currentMonth ? null : date;
                          expandedCategory = null;
                        });
                      },
                      itemBuilder: (_) => [
                        for (final date in available.toList()..sort((a, b) => b.compareTo(a)))
                          PopupMenuItem(
                            value: date,
                            child: Text(date == currentMonth ? 'This month' : _monthTitle.format(date)),
                          ),
                      ],
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      onPressed: period.isBefore(currentMonth) ? () => selectMonth(1) : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => _openReport(context, period, entries, previous),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Monthly report'),
                ),
              ],
            ),
          ),
        ),
        _CashFlowFeature(
          net: net,
          currency: currency,
          previous: previous == null ? null : netCashFlow(previous),
          current: current,
          history: history,
          months: months,
          amounts: amounts,
          onHistory: (range) => setState(() => history = range),
        ),
        const SizedBox(height: 13),
        _CashFlowTotals(earned: earned, spent: spent, currency: currency),
        const SizedBox(height: 32),
        ResponsiveColumns(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                'Transaction activity',
                action: TextButton(
                  onPressed: () => widget.openLedger(month),
                  child: const Text('Open ledger'),
                ),
              ),
              smallGap,
              if (recent.isEmpty)
                const EmptyNotice(
                  'No transactions this month',
                  'Record income or an expense to start this month’s ledger.',
                )
              else ...[
                for (final entry in recent.take(4)) ...[
                  const Divider(height: 1),
                  _TransactionRow(
                    entry: entry,
                    currency: currency,
                    showDate: true,
                    onEdit: () => _editTransaction(context, widget.data, currency, entry: entry),
                  ),
                ],
                const Divider(height: 1),
              ],
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionTitle('Spending by category'),
              smallGap,
              if (breakdown.isEmpty)
                const EmptyNotice(
                  'No expenses recorded',
                  'Expenses in this month will appear here by category.',
                ),
              for (final line in breakdown)
                _SpendingRow(
                  category: line.category,
                  amount: line.amount,
                  spent: spent,
                  currency: currency,
                  expanded: expandedCategory == line.category,
                  entries: recent.where(
                    (entry) => !income(entry) &&
                        (s(entry, 'category').isEmpty ? 'Other' : entry['category']) == line.category,
                  ),
                  onToggle: () => setState(() => expandedCategory =
                      expandedCategory == line.category ? null : line.category),
                  openLedger: () => widget.openLedger(month, category: line.category),
                ),
              if (breakdown.isNotEmpty) const Divider(height: 1),
              const SizedBox(height: 24),
              _Reserves(
                data: widget.data,
                currency: currency,
                openPlans: widget.openPlans,
              ),
            ],
          ),
          left: 3,
          right: 2,
          breakpoint: 760,
        ),
      ],
    );
  }

  void _openReport(
    BuildContext context,
    DateTime period,
    List<Record> entries,
    List<Record>? previous,
  ) {
    final duration = _motion(context, 280);
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: 'provision/monthly-report'),
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (context, _, _) => _MonthlyReport(
          period: period,
          entries: entries,
          previous: previous,
          currency: widget.currency,
        ),
        transitionsBuilder: (context, animation, _, child) {
          final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
          return FadeTransition(
            opacity: eased,
            child: SlideTransition(
              position: eased.drive(Tween(begin: const Offset(0, .018), end: Offset.zero)),
              child: child,
            ),
          );
        },
      ),
    );
  }
}

class _CashFlowFeature extends StatelessWidget {
  const _CashFlowFeature({
    required this.net,
    required this.currency,
    required this.previous,
    required this.current,
    required this.history,
    required this.months,
    required this.amounts,
    required this.onHistory,
  });

  final double net;
  final double? previous;
  final String currency;
  final bool current;
  final int history;
  final List<DateTime> months;
  final List<double> amounts;
  final ValueChanged<int> onHistory;

  @override
  Widget build(BuildContext context) {
    final comparison = previous == null
        ? 'No entries in the previous month'
        : '${_signedCash(net - previous!, currency)} vs. the full previous month';
    return Material(
      color: _forest,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(8)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(21, 21, 21, 13),
        child: ResponsiveColumns(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kicker(current ? 'THIS MONTH’S NET CASH FLOW' : 'MONTHLY NET CASH FLOW', color: gold),
              const SizedBox(height: 12),
              _Figure(
                net,
                (value) => money(value, currency),
                size: 43,
                color: _onForest,
                hero: 'provision-monthly-net',
              ),
              const SizedBox(height: 9),
              const Text(
                'Income less expenses',
                style: TextStyle(color: _forestMuted, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Container(height: 1, color: _forestMuted.withValues(alpha: .24)),
              const SizedBox(height: 12),
              Text(comparison, style: const TextStyle(color: _onForest, fontFeatures: _figures)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Cash flow history', style: TextStyle(color: _onForest, fontWeight: FontWeight.w600)),
                  ),
                  PopupMenuButton<int>(
                    tooltip: 'Cash flow history range',
                    initialValue: history,
                    onSelected: onHistory,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 3, child: Text('3 months')),
                      PopupMenuItem(value: 6, child: Text('6 months')),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
                      child: Tag('$history months', color: gold, icon: Icons.expand_more),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: _CashFlowPlayback(
                  key: ValueKey((months.first, months.last)),
                  months: months,
                  amounts: amounts,
                  currency: currency,
                ),
              ),
            ],
          ),
          breakpoint: 630,
          left: 5,
          right: 7,
        ),
      ),
    );
  }
}

class _CashFlowPlayback extends StatefulWidget {
  const _CashFlowPlayback({
    super.key,
    required this.months,
    required this.amounts,
    required this.currency,
  });

  final List<DateTime> months;
  final List<double> amounts;
  final String currency;

  @override
  State<_CashFlowPlayback> createState() => _CashFlowPlaybackState();
}

class _CashFlowPlaybackState extends State<_CashFlowPlayback>
    with SingleTickerProviderStateMixin {
  static const _millisecondsPerMonth = 950;
  late final AnimationController _timeline = AnimationController(
    vsync: this,
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );
  final _focus = FocusNode(debugLabel: 'Cash flow timeline');

  int get _last => widget.amounts.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.of(context) || ModalRoute.isCurrentOf(context) == false) {
      _timeline.stop();
    }
  }

  @override
  void dispose() {
    _timeline.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _select(int month) {
    _timeline.stop();
    final index = month.clamp(0, _last).toInt();
    setState(() => _timeline.value = index / _last);
  }

  void _togglePlayback() {
    setState(() {
      if (_timeline.isAnimating) {
        _timeline.stop();
        return;
      }

      if (_timeline.value == 1) _timeline.value = 0;
      final remaining = (1 - _timeline.value) * _last;
      _timeline.animateTo(
        1,
        duration: Duration(
          milliseconds: math.max(1, (remaining * _millisecondsPerMonth).round()),
        ),
        curve: Curves.linear,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_last < 1) {
      return Trend(
        widget.amounts,
        color: gold,
        mutedColor: _forestMuted,
        label: 'Monthly net cash flow',
        pointLabels: widget.months.map(_monthTitle.format).toList(),
        formatValue: (value) => money(value, widget.currency),
        bars: true,
      );
    }

    final reduced = MediaQuery.disableAnimationsOf(context);
    String dateAt(int month) => _monthTitle.format(widget.months[month]);
    String amountAt(int month) => money(widget.amounts[month], widget.currency);
    String valueAt(int month) => '${dateAt(month)}, ${amountAt(month)}';
    return AnimatedBuilder(
      animation: _timeline,
      builder: (context, _) {
        final progress = _timeline.value * _last;
        final month = (progress + .000001).floor().clamp(0, _last).toInt();
        final date = dateAt(month);
        final amount = amountAt(month);
        final playing = _timeline.isAnimating;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _select(month - 1),
                const SingleActivator(LogicalKeyboardKey.arrowRight): () => _select(month + 1),
                const SingleActivator(LogicalKeyboardKey.home): () => _select(0),
                const SingleActivator(LogicalKeyboardKey.end): () => _select(_last),
              },
              child: Focus(
                focusNode: _focus,
                onFocusChange: (_) => setState(() {}),
                child: Semantics(
                  label: 'Monthly cash flow timeline',
                  value: '$date, $amount',
                  increasedValue: month < _last ? valueAt(month + 1) : null,
                  decreasedValue: month > 0 ? valueAt(month - 1) : null,
                  hint: 'Use the arrow keys to select a month.',
                  onIncrease: month < _last ? () => _select(month + 1) : null,
                  onDecrease: month > 0 ? () => _select(month - 1) : null,
                  child: SizedBox(
                    height: 128,
                    child: LayoutBuilder(
                      builder: (context, space) {
                        void selectAt(double x) {
                          if (space.maxWidth <= 0) return;
                          final slot = space.maxWidth / widget.amounts.length;
                          _select((x / slot).floor());
                        }

                        return DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: _focus.hasFocus ? gold : Colors.transparent,
                            ),
                          ),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              excludeFromSemantics: true,
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (event) {
                                _focus.requestFocus();
                                selectAt(event.localPosition.dx);
                              },
                              onHorizontalDragUpdate: (event) =>
                                  selectAt(event.localPosition.dx),
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  size: Size.infinite,
                                  painter: _CashFlowCursor(
                                    amounts: widget.amounts,
                                    position: reduced ? month.toDouble() : progress,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            ExcludeSemantics(
              child: Row(
                children: [
                  for (final (i, date) in widget.months.indexed)
                    Expanded(
                      child: Text(
                        _shortMonth.format(date),
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(
                          color: i == month ? gold : _forestMuted,
                          fontSize: 11,
                          fontWeight: i == month ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            AnimatedSwitcher(
              duration: _motion(context, 180),
              layoutBuilder: (active, _) => active ?? const SizedBox.shrink(),
              child: Align(
                key: ValueKey((date, amount)),
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  '$date · $amount',
                  style: const TextStyle(
                    color: _forestMuted,
                    fontSize: 13,
                    fontFeatures: _figures,
                  ),
                ),
              ),
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: _togglePlayback,
                  style: TextButton.styleFrom(foregroundColor: gold),
                  icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  label: Text(playing ? 'Pause' : 'Play history'),
                ),
                IconButton(
                  onPressed: month > 0 ? () => _select(month - 1) : null,
                  tooltip: 'Previous month in chart',
                  color: gold,
                  disabledColor: gold.withValues(alpha: .36),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                IconButton(
                  onPressed: month < _last ? () => _select(month + 1) : null,
                  tooltip: 'Next month in chart',
                  color: gold,
                  disabledColor: gold.withValues(alpha: .36),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _CashFlowCursor extends CustomPainter {
  const _CashFlowCursor({required this.amounts, required this.position});

  final List<double> amounts;
  final double position;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 18 || size.height < 18) return;

    final low = math.min(0.0, amounts.reduce(math.min));
    final high = math.max(0.0, amounts.reduce(math.max));
    const top = 7.0;
    final bottom = size.height - top;
    final step = size.width / amounts.length;
    final cursor = (position + .5) * step;
    final barWidth = math.min(42.0, step * .50);
    final ink = Paint();
    double y(double value) => low == high
        ? (top + bottom) / 2
        : top + (bottom - top) * (high - value) / (high - low);

    ink.color = gold.withValues(alpha: .13);
    for (var i = 0; i <= 3; i++) {
      final line = top + (bottom - top) * i / 3;
      canvas.drawLine(Offset(0, line), Offset(size.width, line), ink);
    }

    ink.color = gold.withValues(alpha: .12);
    canvas.drawRect(
      Rect.fromLTRB(cursor - step * .36, top, cursor + step * .36, bottom),
      ink,
    );

    final baseline = y(0);
    ink.color = gold.withValues(alpha: .56);
    canvas.drawLine(Offset(0, baseline), Offset(size.width, baseline), ink);

    for (final (i, value) in amounts.indexed) {
      final center = (i + .5) * step;
      final end = y(value);
      final emphasis = 1 - (i - position).abs().clamp(0.0, 1.0).toDouble();
      ink.color = gold.withValues(alpha: .42 + .58 * emphasis);
      canvas.drawRect(
        Rect.fromLTRB(
          center - barWidth / 2,
          math.min(baseline, end),
          center + barWidth / 2,
          value == 0 ? baseline + 2 : math.max(baseline, end),
        ),
        ink,
      );
    }
    ink.color = gold;
    canvas.drawCircle(Offset(cursor, top + 2), 2.5, ink);
  }

  @override
  bool shouldRepaint(covariant _CashFlowCursor old) =>
      old.position != position || old.amounts != amounts;
}

class _CashFlowTotals extends StatelessWidget {
  const _CashFlowTotals({required this.earned, required this.spent, required this.currency});

  final double earned, spent;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final rate = earned == 0 ? null : 100 * (earned - spent) / earned;
    final values = [
      ('Income', money(earned, currency)),
      ('Expenses', money(spent, currency)),
      ('Savings rate', rate == null ? '—' : '${rate.toStringAsFixed(1)}%'),
    ];
    return LayoutBuilder(
      builder: (context, space) {
        final standardText = MediaQuery.textScalerOf(context).scale(14) < 20;
        final count = space.maxWidth >= 540 && standardText
            ? 3
            : space.maxWidth >= 300 && standardText
                ? 2
                : 1;
        final theme = Theme.of(context);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              top: BorderSide(color: theme.dividerColor),
              bottom: BorderSide(color: theme.dividerColor),
            ),
          ),
          child: count == 1
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Column(
                    children: [
                      for (final (label, value) in values) _Definition(label, value),
                    ],
                  ),
                )
              : Column(
                  children: [
                    IntrinsicHeight(
                      child: Row(
                        children: [
                          for (final (label, value) in values.take(count))
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(color: theme.dividerColor),
                                  ),
                                ),
                                padding: const EdgeInsets.fromLTRB(14, 11, 12, 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(label, style: TextStyle(color: muted(context), fontSize: 12)),
                                    const SizedBox(height: 4),
                                    Text(
                                      value,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 18,
                                        fontFeatures: _figures,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (count < values.length) ...[
                      const Divider(height: 1),
                      for (final (label, value) in values.skip(count))
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: _Definition(label, value),
                        ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

class _SpendingRow extends StatelessWidget {
  const _SpendingRow({
    required this.category,
    required this.amount,
    required this.spent,
    required this.currency,
    required this.expanded,
    required this.entries,
    required this.onToggle,
    required this.openLedger,
  });

  final String category, currency;
  final double amount, spent;
  final bool expanded;
  final Iterable<Record> entries;
  final VoidCallback onToggle, openLedger;

  @override
  Widget build(BuildContext context) {
    final share = spent == 0 ? 0.0 : amount / spent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        Semantics(
          expanded: expanded,
          child: InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 10, 2, 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(category, style: const TextStyle(fontWeight: FontWeight.w600))),
                      Flexible(
                        child: Text(
                          money(amount, currency),
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontFeatures: _figures),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: expanded ? .5 : 0,
                        duration: _motion(context),
                        child: const Icon(Icons.expand_more, size: 19),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _Allocation(share, label: '$category share of expenses'),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          alignment: Alignment.topCenter,
          duration: _motion(context),
          curve: Curves.easeOutCubic,
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in entries.take(3))
                        _Definition(s(entry, 'title'), money(inRon(entry), currency)),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(onPressed: openLedger, child: const Text('View category in ledger')),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Reserves extends StatelessWidget {
  const _Reserves({required this.data, required this.currency, required this.openPlans});

  final LocalData data;
  final String currency;
  final VoidCallback openPlans;

  @override
  Widget build(BuildContext context) {
    final goals = data.rows('goals');
    final active = data.rows('subscriptions').where((row) => row['status'] == 'Active');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Reserves & commitments'),
        smallGap,
        const Divider(height: 1),
        if (goals.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Set a savings goal to track progress here.'),
          ),
        for (final goal in goals.take(2)) ...[
          const SizedBox(height: 11),
          Text(s(goal, 'title'), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(
            '${money(n(goal, 'saved'), currency)} of ${money(n(goal, 'target'), currency)}',
            style: TextStyle(color: muted(context)),
          ),
          const SizedBox(height: 7),
          _Allocation(_goalProgress(goal), label: '${s(goal, 'title')} progress'),
          const SizedBox(height: 11),
        ],
        const Divider(height: 1),
        _Definition('Active subscriptions per month', money(sum(active, 'amount'), currency)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(onPressed: openPlans, child: const Text('Open plans')),
        ),
      ],
    );
  }
}

class _MonthlyReport extends StatelessWidget {
  const _MonthlyReport({
    required this.period,
    required this.entries,
    required this.previous,
    required this.currency,
  });

  final DateTime period;
  final List<Record> entries;
  final List<Record>? previous;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final earned = total(entries.where(income));
    final spent = total(entries.where((row) => !income(row)));
    final net = earned - spent;
    final previousNet = previous == null ? null : netCashFlow(previous!);
    final breakdown = spendingByCategory(entries);
    final month = monthKey(period);
    return Scaffold(
      appBar: AppBar(title: const Text('Monthly report')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PageTitle(
                    'PROVISION REPORT',
                    _monthTitle.format(period),
                    '${entries.length} ${entries.length == 1 ? 'transaction' : 'transactions'} · Display currency: $currency',
                    action: OutlinedButton.icon(
                      onPressed: () => exportText(
                        context,
                        'provision-report-$month.csv',
                        encodeSheet([
                          ['month', 'section', 'label', 'amount_ron'],
                          [month, 'Cash flow', 'Income', earned.toStringAsFixed(2)],
                          [month, 'Cash flow', 'Expenses', spent.toStringAsFixed(2)],
                          [month, 'Cash flow', 'Net cash flow', net.toStringAsFixed(2)],
                          if (previousNet != null)
                            [month, 'Cash flow', 'Change from prior month', (net - previousNet).toStringAsFixed(2)],
                          for (final item in breakdown)
                            [month, 'Spending', item.category, item.amount.toStringAsFixed(2)],
                        ]),
                        'text/csv',
                      ),
                      icon: const Icon(Icons.download_outlined, size: 19),
                      label: const Text('Export report CSV'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Kicker('NET CASH FLOW'),
                  smallGap,
                  _Figure(
                    net,
                    (value) => money(value, currency),
                    size: 43,
                    hero: 'provision-monthly-net',
                    animateFromZero: false,
                  ),
                  gap,
                  _CashFlowTotals(earned: earned, spent: spent, currency: currency),
                  if (previousNet != null)
                    _Definition('Change from prior month', _signedCash(net - previousNet, currency)),
                  const SizedBox(height: 21),
                  const SectionTitle('Spending by category'),
                  smallGap,
                  if (breakdown.isEmpty)
                    const EmptyNotice('No expenses to report', 'Recorded expenses will appear here by category.'),
                  for (final item in breakdown) ...[
                    const Divider(height: 1),
                    _Definition(item.category, money(item.amount, currency)),
                  ],
                  gap,
                  Text(
                    currency == 'RON'
                        ? 'Report exports use RON.'
                        : 'Displayed amounts use the workspace’s fixed exchange rates. Report exports use RON.',
                    style: TextStyle(color: muted(context)),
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
