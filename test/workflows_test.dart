import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:provision/core/data.dart';
import 'package:provision/main.dart';
import 'package:provision/finance.dart';
import 'package:provision/receipt.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test('reloads local edits, settings and deletes', () async {
    final original = LocalData('test.store', provisionSeed);
    await original.load();
    final pending = original.put('example', {
      'id': 'one',
      'title': 'Persistent',
    });
    final next = original.set('theme', 'dark');
    await Future.wait([pending, next]);
    final reopened = LocalData('test.store', provisionSeed);
    await reopened.load();
    expect(reopened.setting('theme'), 'dark');
    expect(reopened.rows('example').single['title'], 'Persistent');
    await reopened.remove('example', 'one');
    await original.load();
    expect(original.rows('example'), isEmpty);
  });

  testWidgets(
    'renders overview and navigates to every tab on desktop and phone',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final size in [const Size(1440, 1000), const Size(390, 844)]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          provisionApp(LocalData('test.ui', provisionSeed)),
        );
        await tester.pumpAndSettle();
        expect(find.text('MONTHLY BRIEFING'), findsOneWidget);
        for (final label in ['Ledger', 'Plans', 'Insights', 'Overview']) {
          final tab = find.text(label).first;
          await tester.tap(tab);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$label at $size');
        }
        final settings = size.width > 860
            ? find.text('Settings')
            : find.byTooltip('Settings');
        await tester.tap(settings.first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dark').first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    },
  );

  test(
    'CSV preserves quoted data, validates rows, and converts currencies',
    () {
      final rows = decodeCsv(
        'title,kind,category,amount,currency,date\n"Eggs, bread",Expense,Groceries,5,EUR,2026-01-03',
      );
      expect(rows.single['title'], 'Eggs, bread');
      expect(total(rows), 25);
      expect(decodeCsv(encodeCsv(rows)).single['title'], 'Eggs, bread');
      expect(() => decodeCsv('wrong'), throwsFormatException);
    },
  );
  test('forecasts and receipt drafts use explicit figures', () {
    expect(savingsForecast(100, 50, 12, 0), 700);
    expect(purchasingInflation(100, 105), closeTo(5, .01));
    final result = receiptDraft('Market\n2026-04-04\nTotal: 195,30 RON');
    expect(result['amount'], '195.30');
    expect(result['date'], '2026-04-04');
  });

  test('receipt totals accept a currency symbol above the amount', () {
    final euro = receiptDraft('Market\nTotal €\n195,30');
    final dollar = receiptDraft('Market\nAmount due \$\n25.99');
    expect(euro['amount'], '195.30');
    expect(euro['currency'], 'EUR');
    expect(dollar['amount'], '25.99');
    expect(dollar['currency'], 'USD');
  });
}
