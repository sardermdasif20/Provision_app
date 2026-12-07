import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provision/core/data.dart';
import 'package:provision/finance.dart';
import 'package:provision/main.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets('creates, finds, edits and deletes a transaction from the UI', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final data = LocalData('workflow.ledger', provisionSeed);
    await tester.pumpWidget(provisionApp(data));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record transaction'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'QA coffee');
    await tester.enterText(find.byType(TextFormField).at(1), '17.50');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ledger').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'QA coffee');
    await tester.pumpAndSettle();
    final transaction = find.descendant(
      of: find.byType(ListTile),
      matching: find.text('QA coffee'),
    );
    expect(transaction, findsOneWidget);
    await tester.tap(transaction);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '19');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      data
          .rows('ledger')
          .singleWhere((r) => r['title'] == 'QA coffee')['amount'],
      '19',
    );
    await tester.tap(find.byTooltip('Record actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(
      data.rows('ledger').where((r) => r['title'] == 'QA coffee'),
      isEmpty,
    );
  });
}
