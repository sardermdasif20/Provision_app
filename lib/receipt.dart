import 'core/data.dart';
import 'finance.dart';

final _totalLine = RegExp(
  r'^(grand total|total de plat[ăa]|total plat[ăa]|amount due|total)(?=\s|[:=]|$)\s*[:=]?\s*(.*)$',
  caseSensitive: false,
);
final _otherTotal = RegExp(
  r'^(?:tva|tax|vat|items?|discount|net|subtotal|cash|change|savings)\b',
  caseSensitive: false,
);
final _priceText = RegExp(r'\d[\d.,\u00a0\u202f ]*');
final _currencyOnly = RegExp(
  r'^(?:RON|LEI|EUR|USD|€|\$)$',
  caseSensitive: false,
);
final _amountOnly = RegExp(
  r'^(?:(?:RON|LEI|EUR|USD|€|\$)\s*)?\d[\d.,\s]*(?:RON|LEI|EUR|USD|€|\$)?$',
  caseSensitive: false,
);
final _receiptDate = RegExp(
  r'\b(?:\d{4}-\d{2}-\d{2}|\d{1,2}[./]\d{1,2}[./]\d{4})\b',
);

Record receiptDraft(String text) {
  final lines = text
      .replaceFirst(RegExp(r'^\ufeff'), '')
      .split(RegExp(r'[\r\n]+'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();
  if (lines.isEmpty) {
    throw const FormatException('The receipt contains no text.');
  }

  ({double amount, String line, int priority})? total;
  for (var index = 0; index < lines.length; index++) {
    final match = _totalLine.firstMatch(lines[index]);
    if (match == null) continue;
    final label = match.group(1)!.toLowerCase();
    final remainder = match.group(2)!.trim();
    if (_otherTotal.hasMatch(remainder)) continue;

    // Some receipt printers put the amount on the line after its label.
    final onlyCurrency = _currencyOnly.hasMatch(remainder);
    var value = remainder;
    if (remainder.isEmpty || onlyCurrency) {
      if (index + 1 >= lines.length || !_amountOnly.hasMatch(lines[index + 1])) {
        continue;
      }
      value = '$remainder ${lines[index + 1]}'.trim();
    }
    final amount = _readReceiptPrice(value);
    if (amount == null) continue;
    final priority = label == 'total' ? 0 : 1;
    if (total == null || priority >= total.priority) {
      total = (amount: amount, line: value, priority: priority);
    }
  }

  final totalText = total?.line ?? '';
  final currency = currencies.where(
    (code) => RegExp('\\b$code\\b', caseSensitive: false).hasMatch(totalText),
  ).firstOrNull ?? (totalText.contains('€')
          ? 'EUR'
          : totalText.contains(r'$')
              ? 'USD'
              : 'RON');

  return {
    'title': lines.first,
    'kind': 'Expense',
    'category': 'Other',
    'currency': currency,
    'amount': total?.amount.toStringAsFixed(2) ?? '',
    'date': _readReceiptDate(text) ?? today(),
  };
}

double? _readReceiptPrice(String text) {
  final match = _priceText.firstMatch(text);
  if (match == null || text.substring(0, match.start).trimRight().endsWith('-')) {
    return null;
  }
  var value = match.group(0)!.replaceAll(RegExp(r'[\s\u00a0\u202f]'), '');
  final separator = value.lastIndexOf(RegExp(r'[,.]'));
  if (separator >= 0) {
    final fraction = value.substring(separator + 1);
    final digits = value.substring(0, separator).replaceAll(RegExp(r'[,.]'), '');
    value = fraction.isEmpty || fraction.length == 3
        ? value.replaceAll(RegExp(r'[,.]'), '')
        : '$digits.$fraction';
  }
  final amount = double.tryParse(value);
  return amount != null && amount.isFinite && amount > 0 ? amount : null;
}

String? _readReceiptDate(String text) {
  for (final match in _receiptDate.allMatches(text)) {
    final printed = match.group(0)!;
    final parts = printed.split(RegExp(r'[./]'));
    final date = parts.length == 1
        ? printed
        : '${parts[2]}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}';
    final parsed = DateTime.tryParse(date);
    if (parsed != null && isoDay(parsed) == date) return date;
  }
  return null;
}
