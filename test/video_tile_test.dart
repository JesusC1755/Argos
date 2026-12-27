import 'package:argos/core/theme/app_theme.dart';
import 'package:argos/domain/models/video_summary.dart';
import 'package:argos/presentation/widgets/video_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const video = VideoSummary(
    id: 'video',
    title: 'Un video',
    channel: 'Canal',
    duration: Duration(minutes: 2),
    viewsText: '1,3\u00a0K visualizaciones',
    publishedText: 'hace 2 días',
  );

  Future<void> pumpTile(WidgetTester tester, {bool inset = false}) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: VideoTile(video: video, onTap: () {}, progress: 0.4, inset: inset),
        ),
      ));

  testWidgets('Inicio alinea el título con la miniatura y abrevia las vistas', (tester) async {
    await pumpTile(tester, inset: true);

    final thumbnail = tester.getRect(find.byType(VideoThumbnail));
    expect(thumbnail.left, 12);
    expect(tester.getTopLeft(find.text('Un video')).dx, thumbnail.left);
    expect(find.text('Canal · 1,3 mil vistas · hace 2 días'), findsOneWidget);
    expect(find.text('02:00'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 0.4);
  });

  testWidgets('la tarjeta estándar conserva la miniatura de borde a borde y sus metadatos', (tester) async {
    await pumpTile(tester);

    expect(tester.getTopLeft(find.byType(VideoThumbnail)).dx, 0);
    expect(find.text('Canal · 1,3\u00a0K visualizaciones · hace 2 días'), findsOneWidget);
  });

  testWidgets('las miniaturas de carga conservan el tamaño y el margen de la tarjeta real', (tester) async {
    for (final inset in [true, false]) {
      await pumpTile(tester, inset: inset);
      final thumbnail = tester.getRect(find.byType(VideoThumbnail));

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: VideoListSkeleton(inset: inset, count: 1),
        ),
      ));
      expect(tester.getRect(find.byType(AspectRatio)), thumbnail);
    }
  });
}
