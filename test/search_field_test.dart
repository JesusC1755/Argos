import 'package:argos/core/theme/app_theme.dart';
import 'package:argos/presentation/widgets/search_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<TextEditingController> pump(WidgetTester tester, {String text = '', VoidCallback? onTap, VoidCallback? onClear}) async {
    final controller = TextEditingController(text: text);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SearchField(controller: controller, onTap: onTap, onClear: onClear)),
    ));
    return controller;
  }

  testWidgets('sin texto muestra Buscar en gris y oculta la X', (tester) async {
    await pump(tester);
    expect(find.text('Buscar'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration?.hintStyle?.color, AppTheme.muted);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });

  testWidgets('la X aparece al escribir y borra todo el texto', (tester) async {
    final controller = await pump(tester);
    await tester.enterText(find.byType(TextField), 'shakira');
    await tester.pump();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });

  testWidgets('con onClear la X hace eso y no borra el texto', (tester) async {
    var cleared = 0;
    final controller = await pump(tester, text: 'recetas', onTap: () {}, onClear: () => cleared++);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(cleared, 1);
    expect(controller.text, 'recetas');
  });
}
