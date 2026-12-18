import 'package:argos/core/theme/app_theme.dart';
import 'package:argos/presentation/widgets/filter_chip_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester, {String selected = 'a', bool useFeedStyle = false}) async {
    final tapped = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: FilterChipBar<String>(
          options: const ['a', 'b', 'c'],
          selected: selected,
          label: (option) => 'Opción $option',
          onSelected: tapped.add,
          useFeedStyle: useFeedStyle,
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

  testWidgets('el estilo de los feeds aplica el violeta a la opción elegida', (tester) async {
    final tapped = await pump(tester, useFeedStyle: true);
    final chip = find.widgetWithText(ChoiceChip, 'Opción a');
    final context = tester.element(chip);
    final colors = Theme.of(context).colorScheme;
    final chipTheme = ChipTheme.of(context);

    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
    expect(chipTheme.checkmarkColor, colors.primary);
    expect(chipTheme.secondarySelectedColor, Color.alphaBlend(colors.primary.withValues(alpha: 0.20), colors.surface));
    await tester.tap(find.text('Opción b'));
    expect(tapped, ['b']);
  });
}
