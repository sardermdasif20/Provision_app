import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'core/data.dart';

const currencies = ['RON', 'EUR', 'USD'];
const categories = [
  'Income',
  'Housing',
  'Groceries',
  'Transport',
  'Lifestyle',
  'Utilities',
  'Other',
];
const exchange = {'RON': 1.0, 'EUR': 5.0, 'USD': 4.65};
double inRon(Record entry) =>
    n(entry, 'amount') * (exchange[entry['currency']] ?? 1);
double total(Iterable<Record> entries) =>
    entries.fold(0, (a, b) => a + inRon(b));
double netCashFlow(Iterable<Record> entries) => entries.fold(
  0,
  (balance, entry) => balance + (income(entry) ? inRon(entry) : -inRon(entry)),
);

List<({String category, double amount})> spendingByCategory(
  Iterable<Record> entries,
) {
  final groups = <String, double>{};
  for (final entry in entries) {
    if (income(entry)) continue;
    final name = s(entry, 'category');
    final category = name.isEmpty ? 'Other' : name;
    groups.update(
      category,
      (amount) => amount + inRon(entry),
      ifAbsent: () => inRon(entry),
    );
  }
  return [
    for (final group in groups.entries)
      (category: group.key, amount: group.value),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
}

double purchasingInflation(double previous, double current) =>
    100 * (current / previous - 1);
double savingsForecast(
  double start,
  double monthly,
  int months,
  double annual,
) {
  final rate = annual / 1200;
  if (rate == 0) return start + monthly * months;
  final growth = math.pow(1 + rate, months);
  return start * growth + monthly * (growth - 1) / rate;
}

final _moneyFormat = NumberFormat('#,##0.00', 'en');

String money(double ron, String currency) {
  final amount = _moneyFormat.format(ron / (exchange[currency] ?? 1));
  return '$currency $amount';
}

String monthKey(DateTime date) => isoDay(date).substring(0, 7);
List<Record> monthEntries(List<Record> items, String month) =>
    items.where((r) => s(r, 'date').startsWith(month)).toList();
bool income(Record item) => item['kind'] == 'Income';

Record transaction(
  String title,
  double amount,
  String category,
  String date, {
  String kind = 'Expense',
}) => {
  'id': '$date-$title',
  'title': title,
  'amount': '$amount',
  'kind': kind,
  'category': category,
  'currency': 'RON',
  'date': date,
};

Map<String, List<Record>> provisionSeed() {
  final now = DateTime.now();
  final ledger = <Record>[];
  for (var offset = -5; offset <= 0; offset++) {
    final date = DateTime(now.year, now.month + offset);
    final first = isoDay(date);
    String at(int day) => isoDay(
      DateTime(
        date.year,
        date.month,
        day.clamp(1, offset == 0 ? now.day : 28).toInt(),
      ),
    );
    ledger.addAll([
      transaction(
        'Net salary',
        6800 + offset * 145,
        'Income',
        first,
        kind: 'Income',
      ),
      transaction('Apartment rent', 2180, 'Housing', at(2)),
      transaction(
        'Weekly groceries',
        438 + (offset % 3) * 55,
        'Groceries',
        at(4),
      ),
      transaction('Metro passes', 85, 'Transport', at(6)),
      transaction('Internet and mobile', 160, 'Utilities', at(8)),
      transaction(
        'Dinner with friends',
        179 + (offset % 4) * 32,
        'Lifestyle',
        at(10),
      ),
      transaction('Home supplies', 392 + (offset % 3) * 179, 'Other', at(12)),
      transaction(
        'Market produce',
        322 + (offset % 2) * 248,
        'Groceries',
        at(14),
      ),
      transaction('Electricity', 347 + (offset % 3) * 85, 'Utilities', at(16)),
    ]);
  }
  return {
    'settings': [
      {'name': 'Personal finance', 'currency': 'RON'},
    ],
    'ledger': ledger,
    'budgets': [
      {
        'id': 'b1',
        'title': 'Groceries',
        'month': monthKey(now),
        'amount': '1050',
      },
      {
        'id': 'b2',
        'title': 'Lifestyle',
        'month': monthKey(now),
        'amount': '450',
      },
      {
        'id': 'b3',
        'title': 'Utilities',
        'month': monthKey(now),
        'amount': '650',
      },
      {'id': 'b4', 'title': 'Other', 'month': monthKey(now), 'amount': '350'},
    ],
    'goals': [
      {
        'id': 'g1',
        'title': 'Emergency reserve',
        'saved': '4300',
        'target': '9000',
        'date': dayOffset(140),
      },
      {
        'id': 'g2',
        'title': 'Summer rail trip',
        'saved': '970',
        'target': '1800',
        'date': dayOffset(180),
      },
    ],
    'subscriptions': [
      {
        'id': 's1',
        'title': 'Cloud storage',
        'amount': '14.99',
        'date': dayOffset(9),
        'status': 'Active',
      },
      {
        'id': 's2',
        'title': 'Music plan',
        'amount': '28',
        'date': dayOffset(19),
        'status': 'Active',
      },
    ],
    'prices': [
      for (final (index, price) in [
        18.5,
        19.9,
        21.3,
        20.49,
        22.1,
        21.9,
      ].indexed)
        {
          'id': 'p$index',
          'title': 'Coffee · 250 g',
          'shop': 'Neighborhood market',
          'amount': '$price',
          'date': dayOffset(index * 30 - 150),
        },
      {
        'id': 'p9',
        'title': 'Coffee · 250 g',
        'shop': 'Online grocery',
        'amount': '19.49',
        'date': today(),
      },
      {
        'id': 'p10',
        'title': 'Eggs · 10 pack',
        'shop': 'Neighborhood market',
        'amount': '13.9',
        'date': today(),
      },
      {
        'id': 'p11',
        'title': 'Eggs · 10 pack',
        'shop': 'Online grocery',
        'amount': '15.2',
        'date': today(),
      },
    ],
  };
}

const csvFields = ['title', 'kind', 'category', 'amount', 'currency', 'date'];
String encodeCsv(List<Record> rows) => encodeSheet([
  csvFields,
  for (final row in rows) [for (final key in csvFields) s(row, key)],
]);

final _spreadsheetFormula = RegExp(r"^'*[ \t\r\n]*[=+@-]|^'*[\t\r\n]");
final _plainNumber = RegExp(r'^-?\d+(?:\.\d+)?$');

String encodeSheet(Iterable<List<String>> rows) => rows.map((cells) {
  return cells.map((cell) {
    // Double an existing escape so a Provision export can restore the text.
    final safe = _spreadsheetFormula.hasMatch(cell) && !_plainNumber.hasMatch(cell)
        ? "'$cell"
        : cell;
    return '"${safe.replaceAll('"', '""')}"';
  }).join(',');
}).join('\r\n');

List<Record> decodeCsv(String text) {
  final rows = <List<String>>[];
  var cells = <String>[],
      value = StringBuffer(),
      quoted = false,
      closed = false;
  final input = text.startsWith('\ufeff') ? text.substring(1) : text;
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    if (quoted) {
      if (ch != '"') {
        value.write(ch);
      } else if (i + 1 < input.length && input[i + 1] == '"') {
        value.write('"');
        i++;
      } else {
        quoted = false;
        closed = true;
      }
    } else if (ch == ',' || ch == '\r' || ch == '\n') {
      cells.add(value.toString());
      value = StringBuffer();
      closed = false;
      if (ch == ',') continue;
      if (ch == '\r' && i + 1 < input.length && input[i + 1] == '\n') i++;
      if (cells.any((cell) => cell.isNotEmpty)) rows.add(cells);
      cells = [];
    } else if (ch == '"' && value.isEmpty && !closed) {
      quoted = true;
    } else {
      if (closed || ch == '"') {
        throw const FormatException('Check the CSV quoting.');
      }
      value.write(ch);
    }
  }
  if (quoted) {
    throw const FormatException('The CSV has an unfinished quoted field.');
  }
  cells.add(value.toString());
  if (cells.any((cell) => cell.isNotEmpty)) rows.add(cells);
  if (rows.isEmpty || rows.first.join(',') != csvFields.join(',')) {
    throw const FormatException(
      'Use columns title, kind, category, amount, currency, date.',
    );
  }
  return [
    for (final (index, row) in rows.skip(1).indexed) _csvRecord(row, index + 2),
  ];
}

Record _csvRecord(List<String> cells, int line) {
  if (cells.length != csvFields.length) {
    throw FormatException('Row $line should have six columns.');
  }
  final r = Map<String, String>.fromIterables(
    csvFields,
    cells.map((cell) {
      if (cell.startsWith("'") && _spreadsheetFormula.hasMatch(cell)) {
        return cell.substring(1).trim();
      }
      return cell.trim();
    }),
  );
  final amount = double.tryParse(s(r, 'amount'));
  final date = DateTime.tryParse(s(r, 'date'));
  if (s(r, 'title').isEmpty ||
      !['Income', 'Expense'].contains(r['kind']) ||
      !categories.contains(r['category']) ||
      !currencies.contains(r['currency']) ||
      amount == null ||
      !amount.isFinite ||
      amount <= 0 ||
      amount > 100000000 ||
      date == null ||
      s(r, 'date') != isoDay(date)) {
    throw FormatException(
      'Row $line has an invalid title, amount, date, category, kind or currency.',
    );
  }
  return {...r, 'id': '${recordId()}-csv-$line'};
}
