import 'package:argos/presentation/widgets/video_title_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('muestra el título y sus vistas y fecha', (tester) async {
    await tester.pumpWidget(_app(const VideoTitleHeader(title: 'HOPI SENDÉ', stats: '9,5 M de visualizaciones · hace 3 meses')));
    expect(find.text('HOPI SENDÉ'), findsOneWidget);
    expect(find.textContaining('9,5 M de visualizaciones · hace 3 meses'), findsOneWidget);
  });

  testWidgets('sin descripción no se ofrece «…más» ni responde al toque', (tester) async {
    await tester.pumpWidget(_app(const VideoTitleHeader(title: 'HOPI SENDÉ', stats: '9,5 M de visualizaciones')));
    expect(find.textContaining('…más'), findsNothing);
    expect(tester.widget<InkWell>(find.byType(InkWell)).onTap, isNull);
  });

  testWidgets('con descripción termina en «…más» y tocar el título la abre', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(VideoTitleHeader(title: 'HOPI SENDÉ', stats: '9,5 M de visualizaciones', onTap: () => taps++)));
    expect(find.textContaining('…más', findRichText: true), findsOneWidget);
    await tester.tap(find.text('HOPI SENDÉ'));
    expect(taps, 1);
  });

  testWidgets('con descripción pero sin vistas sigue ofreciendo «…más»', (tester) async {
    await tester.pumpWidget(_app(VideoTitleHeader(title: 'HOPI SENDÉ', onTap: () {})));
    expect(find.textContaining('…más', findRichText: true), findsOneWidget);
  });
}
