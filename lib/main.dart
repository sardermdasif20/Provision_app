import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'core/data.dart';
import 'core/io.dart';
import 'core/ui.dart';
import 'finance.dart';
import 'receipt.dart';
import 'storage.dart';

part 'provision_briefing.dart';
part 'provision_ledger.dart';
part 'provision_plans.dart';
part 'provision_insights.dart';

const brand = Brand(
  'Provision',
  'Personal finance and cost of living',
  'Personal finance',
  Icons.account_balance_outlined,
  Color(0xff23513d),
  Color(0xfff7f3e8),
  Color(0xff262a24),
  Color(0xffadd3b9),
  serif: true,
  sidebar: Color(0xff142e25),
  darkPaper: Color(0xff141c18),
  darkSurface: Color(0xff1c2821),
  alertsLabel: 'Subscription reminders',
  alertsDescription: 'Flag upcoming and overdue renewals in your plans.',
);

const gold = Color(0xffefd08e);
const _forest = Color(0xff153e30);
const _onForest = Color(0xfffcf6e8);
const _forestMuted = Color(0xffceded1);

const transactionFields = [
  Field('title', 'Description'),
  Field('kind', 'Type', options: ['Expense', 'Income']),
  Field('category', 'Category', options: categories),
  Field('amount', 'Amount', number: true, min: .01, max: 100000000),
  Field('currency', 'Currency', options: currencies),
  Field('date', 'Date', date: true),
];

final _monthTitle = DateFormat('MMMM yyyy');
final _shortMonth = DateFormat('MMM');
final _dayTitle = DateFormat('d MMM yyyy');
final _dayGroup = DateFormat('EEE, d MMM yyyy');
const _figures = [FontFeature.tabularFigures()];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(provisionApp(provisionStorage()));
}

Widget provisionApp(LocalData data) => _ProvisionApp(data: data);

class _ProvisionApp extends StatefulWidget {
  const _ProvisionApp({required this.data});

  final LocalData data;

  @override
  State<_ProvisionApp> createState() => _ProvisionAppState();
}

class _ProvisionAppState extends State<_ProvisionApp> {
  final ledger = ValueNotifier<_LedgerScope?>(null);

  @override
  void dispose() {
    ledger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PortfolioApp(
    brand: brand,
    data: widget.data,
    destinations: const [
      Destination('Overview', Icons.space_dashboard_outlined),
      Destination('Ledger', Icons.receipt_long_outlined),
      Destination('Plans', Icons.flag_outlined),
      Destination('Insights', Icons.insights_outlined),
    ],
    buildPage: (context, tab, go) => Provision._(
      widget.data,
      tab,
      go,
      ledger,
    ),
  );
}

class Provision extends StatelessWidget {
  const Provision(this.data, this.tab, this.go, {super.key})
      : _ledgerScope = null;
  const Provision._(this.data, this.tab, this.go, this._ledgerScope);

  final LocalData data;
  final int tab;
  final ValueChanged<int> go;
  final ValueNotifier<_LedgerScope?>? _ledgerScope;

  @override
  Widget build(BuildContext context) {
    final currency = _currency(data);
    return switch (tab) {
      0 => _Briefing(
        data: data,
        currency: currency,
        openPlans: () => go(2),
        openLedger: (month, {String? category}) {
          _ledgerScope?.value = _LedgerScope(month, category);
          go(1);
        },
      ),
      1 => _Ledger(data: data, currency: currency, scope: _ledgerScope),
      2 => _Plans(data: data, currency: currency),
      _ => _Insights(data: data, currency: currency),
    };
  }
}

String _currency(LocalData data) {
  final code = data.setting('currency', 'RON');
  return currencies.contains(code) ? code : 'RON';
}

DateTime _todayMonth() {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
}

DateTime _shiftMonth(DateTime month, int delta) =>
    DateTime(month.year, month.month + delta);

String _dateLabel(String value, DateFormat format) {
  final day = DateTime.tryParse(value);
  return day == null ? value : format.format(day);
}

String _monthLabel(String value) => _dateLabel('$value-01', _monthTitle);

String _signedCash(double amount, String currency) {
  if (amount.abs() / (exchange[currency] ?? 1) < .005) return money(0, currency);
  final sign = amount < 0 ? '−' : amount > 0 ? '+' : '';
  return '$sign${money(amount.abs(), currency)}';
}

Color _shortfall(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xfff4b29e)
        : const Color(0xff984732);

Duration _motion(BuildContext context, [int milliseconds = 220]) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: milliseconds);

Future<void> _editTransaction(
  BuildContext context,
  LocalData data,
  String currency, {
  Record? entry,
  String? date,
  bool receipt = false,
}) async {
  final edited = await editFields(
    context,
    receipt ? 'Review receipt draft' : entry == null ? 'Record transaction' : 'Edit transaction',
    transactionFields,
    entry ?? {'date': date ?? today(), 'category': 'Groceries', 'currency': currency},
  );
  if (edited == null || !context.mounted) return;
  await perform(
    context,
    () => data.put('ledger', edited),
    success: entry == null || receipt ? 'Transaction recorded.' : 'Transaction updated.',
  );
}

class _Figure extends StatelessWidget {
  const _Figure(
    this.value,
    this.format, {
    this.color,
    this.size = 37,
    this.hero,
    this.animateFromZero = true,
  });

  final double value, size;
  final String Function(double) format;
  final Color? color;
  final Object? hero;
  final bool animateFromZero;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.displaySmall?.copyWith(
      color: color,
      fontSize: size,
      fontFeatures: _figures,
    );
    final figure = TweenAnimationBuilder<double>(
      tween: Tween(begin: animateFromZero ? 0.0 : value, end: value),
      duration: _motion(context, 390),
      curve: Curves.easeOutCubic,
      builder: (context, visible, _) => Text(
        format(visible),
        style: style,
        semanticsLabel: format(value),
      ),
    );
    if (hero == null) return figure;
    return HeroMode(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: Hero(
        tag: hero!,
        child: Material(type: MaterialType.transparency, child: figure),
      ),
    );
  }
}

class _Allocation extends StatelessWidget {
  const _Allocation(this.progress, {this.color, required this.label});

  final double progress;
  final Color? color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: label,
      value: '${(100 * progress).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: progress.clamp(0.0, 1.0).toDouble()),
        duration: _motion(context, 340),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => Container(
          height: 5,
          color: colors.outlineVariant,
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: value,
            child: ColoredBox(color: color ?? colors.primary),
          ),
        ),
      ),
    );
  }
}

class _Definition extends StatelessWidget {
  const _Definition(this.label, this.value, {this.color});

  final String label, value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: TextStyle(color: muted(context)))),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(color: color, fontWeight: FontWeight.w700, fontFeatures: _figures),
          ),
        ),
      ],
    ),
  );
}

class _RecordButton extends StatefulWidget {
  const _RecordButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<_RecordButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  @override
  void dispose() {
    scale.dispose();
    super.dispose();
  }

  void release() {
    scale.animateWith(SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 440, damping: 26),
      scale.value,
      1,
      0,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final button = FilledButton.icon(
      onPressed: widget.onPressed,
      icon: const Icon(Icons.add, size: 19),
      label: const Text('Record transaction'),
    );
    if (MediaQuery.disableAnimationsOf(context)) return button;
    return Listener(
      onPointerDown: (_) => scale.animateTo(.975, duration: const Duration(milliseconds: 75)),
      onPointerUp: (_) => release(),
      onPointerCancel: (_) => release(),
      child: ScaleTransition(scale: scale, child: button),
    );
  }
}

class _OptionsMenu<T> extends StatelessWidget {
  const _OptionsMenu({
    required this.label,
    required this.icon,
    required this.entries,
    required this.onSelected,
    this.selected,
    this.enabled = true,
  });

  final String label;
  final IconData icon;
  final Map<T, String> entries;
  final ValueChanged<T> onSelected;
  final T? selected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PopupMenuButton<T>(
      tooltip: label,
      initialValue: selected,
      enabled: enabled,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final entry in entries.entries)
          PopupMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: enabled ? colors.primary : muted(context)),
            const SizedBox(width: 7),
            Flexible(child: Text(label, style: TextStyle(color: enabled ? colors.onSurface : muted(context)))),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more, size: 16),
          ],
        ),
      ),
    );
  }
}
