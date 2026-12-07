part of 'main.dart';

enum _PlanArea { budgets, savings, subscriptions }

double _goalProgress(Record goal) {
  final target = n(goal, 'target');
  return target <= 0 ? 0 : n(goal, 'saved') / target;
}

class _Plans extends StatefulWidget {
  const _Plans({required this.data, required this.currency});

  final LocalData data;
  final String currency;

  @override
  State<_Plans> createState() => _PlansState();
}

class _PlansState extends State<_Plans> {
  _PlanArea area = _PlanArea.budgets;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final currency = widget.currency;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageTitle(
          'PLANNING',
          'Plans & commitments',
          'Set spending limits, track savings goals and review renewals.',
        ),
        const SizedBox(height: 17),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [
            for (final (option, label) in [
              (_PlanArea.budgets, 'Budgets'),
              (_PlanArea.savings, 'Savings'),
              (_PlanArea.subscriptions, 'Subscriptions'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: area == option,
                onSelected: (selected) {
                  if (selected) setState(() => area = option);
                },
              ),
          ],
        ),
        const SizedBox(height: 21),
        AnimatedSwitcher(
          duration: _motion(context),
          layoutBuilder: (active, _) => active ?? const SizedBox.shrink(),
          child: switch (area) {
            _PlanArea.budgets => _BudgetReview(data: data, currency: currency),
            _PlanArea.savings => _SavingsPlans(data: data, currency: currency),
            _PlanArea.subscriptions => _Subscriptions(data: data, currency: currency),
          },
        ),
      ],
    );
  }
}

class _BudgetReview extends StatefulWidget {
  const _BudgetReview({required this.data, required this.currency});

  final LocalData data;
  final String currency;

  @override
  State<_BudgetReview> createState() => _BudgetReviewState();
}

class _BudgetReviewState extends State<_BudgetReview> {
  String? selectedMonth;
  String? expanded;
  bool saving = false;

  Future<void> edit(String month, [Record? budget]) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final result = await editFields(
        context,
        budget == null ? 'Add budget' : 'Edit budget',
        const [
          Field('title', 'Category', options: categories),
          Field('month', 'Month', hint: 'YYYY-MM'),
          Field('amount', 'Limit in RON', number: true, min: .01, max: 100000000),
        ],
        budget ?? {'month': month},
      );
      if (result == null || !mounted) return;
      final period = s(result, 'month');
      await perform(context, () async {
        if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(period)) {
          throw const FormatException('Use YYYY-MM for the budget month.');
        }
        await widget.data.put('budgets', result, validate: (budgets) {
          if (budgets.any(
            (row) => row['id'] != result['id'] &&
                row['title'] == result['title'] &&
                row['month'] == period,
          )) {
            throw const FormatException('This category already has a budget for that month.');
          }
        });
        if (mounted) setState(() => selectedMonth = period);
      }, success: 'Budget saved.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = monthKey(DateTime.now());
    final currency = widget.currency;
    final all = widget.data.rows('budgets');
    final months = {
      current,
      if (selectedMonth != null) selectedMonth!,
      for (final budget in all)
        if (s(budget, 'month').isNotEmpty) s(budget, 'month'),
    }.toList()..sort((a, b) => b.compareTo(a));
    final month = selectedMonth ?? current;
    final budgets = all.where((budget) => budget['month'] == month).toList()
      ..sort((a, b) => s(a, 'title').compareTo(s(b, 'title')));
    final entries = monthEntries(widget.data.rows('ledger'), month);
    final spentByCategory = {
      for (final line in spendingByCategory(entries)) line.category: line.amount,
    };
    final allocated = sum(budgets, 'amount');
    final used = budgets.fold(
      0.0,
      (sum, budget) => sum + (spentByCategory[s(budget, 'title')] ?? 0),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Monthly allocations', description: 'Track actual spending against each category limit.'),
        gap,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _OptionsMenu<String>(
              label: _monthLabel(month),
              icon: Icons.calendar_today_outlined,
              selected: month,
              onSelected: (value) => setState(() {
                selectedMonth = value;
                expanded = null;
              }),
              entries: {for (final option in months) option: _monthLabel(option)},
            ),
            FilledButton.icon(
              onPressed: saving ? null : () => edit(month),
              icon: const Icon(Icons.add, size: 19),
              label: const Text('Add budget'),
            ),
          ],
        ),
        gap,
        if (budgets.isEmpty)
          const EmptyNotice(
            'No budgets for this month',
            'Add a category limit to compare it with your ledger.',
          )
        else ...[
          const Divider(height: 1),
          _Definition('Total allocated', money(allocated, currency)),
          _Definition('Spent in budgeted categories', money(used, currency)),
          _Definition(
            used > allocated ? 'Over total allocation' : 'Total allocation left',
            money((allocated - used).abs(), currency),
            color: used > allocated ? _shortfall(context) : accent(context),
          ),
          const SizedBox(height: 12),
          for (final budget in budgets)
            _BudgetLine(
              budget: budget,
              used: spentByCategory[s(budget, 'title')] ?? 0,
              currency: currency,
              expanded: expanded == s(budget, 'id'),
              onToggle: () => setState(() {
                final id = s(budget, 'id');
                expanded = expanded == id ? null : id;
              }),
              onEdit: saving ? null : () => edit(month, budget),
              onDelete: () => deleteRecord(
                context,
                title: '${s(budget, 'title')} budget',
                remove: () => widget.data.remove('budgets', s(budget, 'id')),
              ),
            ),
          const Divider(height: 1),
        ],
      ],
    );
  }
}

class _BudgetLine extends StatelessWidget {
  const _BudgetLine({
    required this.budget,
    required this.used,
    required this.currency,
    required this.expanded,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final Record budget;
  final double used;
  final String currency;
  final bool expanded;
  final VoidCallback onToggle, onDelete;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final title = s(budget, 'title');
    final limit = n(budget, 'amount');
    final remaining = limit - used;
    final tone = remaining < 0 ? _shortfall(context) : accent(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        Semantics(
          expanded: expanded,
          child: InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
                      Flexible(
                        child: Text(
                          '${money(remaining.abs(), currency)} ${remaining < 0 ? 'over' : 'left'}',
                          textAlign: TextAlign.end,
                          style: TextStyle(color: tone, fontWeight: FontWeight.w600, fontFeatures: _figures),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AnimatedRotation(
                        turns: expanded ? .5 : 0,
                        duration: _motion(context),
                        child: const Icon(Icons.expand_more, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  _Allocation(limit <= 0 ? 0 : used / limit, color: tone, label: '$title budget used'),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          alignment: Alignment.topCenter,
          duration: _motion(context),
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Definition('Recorded expenses', money(used, currency)),
                      _Definition('Budget limit', money(limit, currency)),
                      if (remaining < 0)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            'Reduce spending by ${money(-remaining, currency)} to bring this category within its limit.',
                            style: TextStyle(color: tone),
                          ),
                        ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(onPressed: onEdit, child: const Text('Edit budget')),
                          TextButton(
                            onPressed: onDelete,
                            style: TextButton.styleFrom(foregroundColor: _shortfall(context)),
                            child: const Text('Delete budget'),
                          ),
                        ],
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

class _SavingsPlans extends StatelessWidget {
  const _SavingsPlans({required this.data, required this.currency});

  final LocalData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final goals = data.rows('goals');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Savings goals', description: 'Set targets and update what you’ve put aside.'),
        if (goals.isNotEmpty) ...[
          gap,
          const Divider(height: 1),
          _Definition('Set aside across goals', money(sum(goals, 'saved'), currency)),
          _Definition('Combined targets', money(sum(goals, 'target'), currency)),
        ],
        gap,
        CollectionView(
          data: data,
          table: 'goals',
          singular: 'goal',
          icon: Icons.savings_outlined,
          fields: const [
            Field('title', 'Goal'),
            Field('saved', 'Saved in RON', number: true, min: 0, max: 100000000),
            Field('target', 'Target in RON', number: true, min: .01, max: 100000000),
            Field('date', 'Target date', date: true, optional: true),
          ],
          subtitle: (row) {
            final date = s(row, 'date');
            return [
              '${money(n(row, 'saved'), currency)} of ${money(n(row, 'target'), currency)}',
              if (date.isNotEmpty) 'Due ${_dateLabel(date, _dayTitle)}',
            ].join(' · ');
          },
          details: (row) => _Allocation(_goalProgress(row), label: '${s(row, 'title')} progress'),
        ),
      ],
    );
  }
}

class _Subscriptions extends StatelessWidget {
  const _Subscriptions({required this.data, required this.currency});

  final LocalData data;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final active = data.rows('subscriptions').where((row) => row['status'] == 'Active');
    final reminders = data.setting('alerts', 'yes') == 'yes';
    final deadline = dayOffset(14);
    final now = today();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          'Recurring costs',
          description: 'Keep track of services, renewal dates and monthly costs.',
        ),
        gap,
        const Divider(height: 1),
        _Definition('Active subscriptions', '${active.length}'),
        _Definition('Monthly cost', money(sum(active, 'amount'), currency)),
        if (reminders && active.isNotEmpty)
          _Definition(
            'Due within 14 days or overdue',
            '${active.where((row) => s(row, 'date').isNotEmpty && s(row, 'date').compareTo(deadline) <= 0).length}',
          ),
        gap,
        CollectionView(
          data: data,
          table: 'subscriptions',
          singular: 'subscription',
          filter: 'status',
          icon: Icons.repeat,
          initial: {'date': now},
          fields: const [
            Field('title', 'Service'),
            Field('amount', 'Monthly cost in RON', number: true, min: .01, max: 100000000),
            Field('date', 'Next renewal', date: true),
            Field('status', 'Status', options: ['Active', 'Paused', 'Cancelled']),
          ],
          subtitle: (row) =>
              '${money(n(row, 'amount'), currency)}/mo · ${_dateLabel(s(row, 'date'), _dayTitle)}',
          badge: (row) {
            final date = s(row, 'date');
            if (reminders && row['status'] == 'Active' && date.isNotEmpty) {
              if (date.compareTo(now) < 0) return 'Renewal overdue';
              if (date.compareTo(deadline) <= 0) return 'Renewal due soon';
            }
            return s(row, 'status');
          },
        ),
      ],
    );
  }
}
