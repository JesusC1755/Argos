import 'dart:convert';

import 'dart:async';

import 'package:argos/domain/models/share_target.dart';
import 'package:argos/presentation/controllers/share_controller.dart';
import 'package:argos/presentation/widgets/share_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// PNG de 1×1 píxel, para que `Image.memory` tenga algo que decodificar.
final Uint8List _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

void main() {
  late FakeShare engine;
  late ShareController share;

  setUp(() {
    engine = FakeShare()..available.addAll([ShareTarget(id: 'wa/Send', label: 'WhatsApp', icon: _png)]);
    share = ShareController(engine: engine);
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showShareSheet(context, share: share, link: 'https://youtu.be/abc', subject: 'Un video'),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('muestra copiar, las apps y más, con las apps en círculos', (tester) async {
    await open(tester);
    expect(find.text('Compartir'), findsOneWidget);
    expect(find.text('Copiar enlace'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Más'), findsOneWidget);
    expect(find.byType(ClipOval), findsNWidgets(3));
  });

  group('con muchas apps', () {
    setUp(() {
      engine.available
        ..clear()
        ..addAll([
          for (var i = 0; i < 20; i++) ShareTarget(id: 'app$i/Send', label: 'App $i', icon: _png),
        ]);
    });

    testWidgets('recogido solo se ve la primera fila y arrastrando hacia arriba se ven todas', (tester) async {
      await open(tester);
      expect(find.text('App 0'), findsOneWidget);
      expect(find.text('App 19'), findsNothing);

      await tester.drag(find.text('Compartir'), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text('App 8'), findsOneWidget);
    });

    testWidgets('arrastrar hacia abajo desde recogido lo cierra', (tester) async {
      await open(tester);
      await tester.drag(find.text('Compartir'), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(find.text('Compartir'), findsNothing);
    });
  });

  testWidgets('con las apps ya leídas salen al instante, sin esperar a la lectura nueva', (tester) async {
    await share.refresh();
    engine.gate = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showShareSheet(context, share: share, link: 'https://youtu.be/abc'),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(engine.targetRequests, 2, reason: 'la lectura nueva sigue pendiente por detrás');
  });

  testWidgets('tocar una app le envía el enlace y cierra el menú', (tester) async {
    await open(tester);
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(engine.sentTo.single, (targetId: 'wa/Send', text: 'https://youtu.be/abc', subject: 'Un video'));
    expect(find.text('Compartir'), findsNothing);
  });

  testWidgets('Más abre el selector del sistema con el enlace', (tester) async {
    await open(tester);
    await tester.tap(find.text('Más'));
    await tester.pumpAndSettle();
    expect(engine.chooserTexts, ['https://youtu.be/abc']);
  });

  testWidgets('copiar el enlace lo deja en el portapapeles y avisa', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    await open(tester);
    await tester.tap(find.text('Copiar enlace'));
    await tester.pumpAndSettle();
    expect(copied, 'https://youtu.be/abc');
    expect(find.text('Enlace copiado'), findsOneWidget);
  });
}
