import 'package:argos/presentation/widgets/filter_chip_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester, {String selected = 'a'}) async {
    final tapped = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FilterChipBar<String>(
          options: const ['a', 'b', 'c'],
          selected: selected,
          label: (option) => 'Opción $option',
          onSelected: tapped.add,
        ),
      ),
    ));
    return tapped;
  }

  testWidgets('muestra un chip por opción con su texto', (tester) async {
    await pump(tester);
    expect(find.text('Opción a'), findsOneWidget);
    expect(find.text('Opción b'), findsOneWidget);
    expect(find.text('Opción c'), findsOneWidget);
  });

  testWidgets('marca la elegida y avisa al tocar otra', (tester) async {
    final tapped = await pump(tester, selected: 'b');
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Opción b')).selected, isTrue);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Opción a')).selected, isFalse);

    await tester.tap(find.text('Opción c'));
    expect(tapped, ['c']);
  });
}
