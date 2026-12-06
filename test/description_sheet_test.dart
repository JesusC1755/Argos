import 'package:argos/domain/models/video_description.dart';
import 'package:argos/presentation/widgets/description_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _text = 'Letra del video\nSalta a 0:17 o visita https://a.com/x con @Canal #Tag';

VideoDescription _description() {
  int at(String part) => _text.indexOf(part);
  return VideoDescription(
    text: _text,
    spans: [
      DescriptionSpan(start: at('0:17'), end: at('0:17') + 4, kind: DescriptionSpanKind.timestamp, time: const Duration(seconds: 17)),
      DescriptionSpan(start: at('https://a.com/x'), end: at('https://a.com/x') + 15, kind: DescriptionSpanKind.link, url: 'https://a.com/x'),
      DescriptionSpan(start: at('@Canal'), end: at('@Canal') + 6, kind: DescriptionSpanKind.channel, channelId: 'UC1'),
      DescriptionSpan(start: at('#Tag'), end: at('#Tag') + 4, kind: DescriptionSpanKind.hashtag),
    ],
    hashtags: const ['#Shakira', '#DaiDai'],
    facts: const [
      DescriptionFact(title: '9,1 M', caption: 'Me gusta'),
      DescriptionFact(title: '23 may', caption: '2026'),
    ],
    viewsText: '1.492.121.314 visualizaciones',
    publishedText: 'hace 6 meses',
  );
}

void main() {
  group('showDescriptionSheet', () {
    Duration? seeked;
    String? openedLink;
    String? openedChannel;

    setUp(() {
      seeked = null;
      openedLink = null;
      openedChannel = null;
    });

    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDescriptionSheet(
                  context,
                  title: 'Dai Dai (Official Video)',
                  description: _description(),
                  onSeek: (time) => seeked = time,
                  onOpenLink: (url) => openedLink = url,
                  onOpenChannel: (id) => openedChannel = id,
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra el título, los datos de la cabecera y los hashtags', (tester) async {
      await open(tester);
      expect(find.text('Descripción'), findsOneWidget);
      expect(find.text('Dai Dai (Official Video)'), findsOneWidget);
      expect(find.text('9,1 M'), findsOneWidget);
      expect(find.text('Me gusta'), findsOneWidget);
      expect(find.text('23 may'), findsOneWidget);
      expect(find.text('#Shakira'), findsOneWidget);
    });

    testWidgets('tocar una marca de tiempo cierra la hoja y salta a ese momento', (tester) async {
      await open(tester);
      await tester.tapOnText(find.textRange.ofSubstring('0:17'));
      await tester.pumpAndSettle();
      expect(seeked, const Duration(seconds: 17));
      expect(find.text('Descripción'), findsNothing);
    });

    testWidgets('tocar un enlace lo abre', (tester) async {
      await open(tester);
      await tester.tapOnText(find.textRange.ofSubstring('https://a.com/x'));
      await tester.pumpAndSettle();
      expect(openedLink, 'https://a.com/x');
    });

    testWidgets('tocar un canal mencionado lo abre', (tester) async {
      await open(tester);
      await tester.tapOnText(find.textRange.ofSubstring('@Canal'));
      await tester.pumpAndSettle();
      expect(openedChannel, 'UC1');
    });

    testWidgets('un hashtag del texto no hace nada al tocarlo', (tester) async {
      await open(tester);
      await tester.tapOnText(find.textRange.ofSubstring('#Tag'));
      await tester.pumpAndSettle();
      expect(find.text('Descripción'), findsOneWidget);
    });

    testWidgets('la X cierra la hoja', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('Descripción'), findsNothing);
    });
  });
}
