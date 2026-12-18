import 'package:argos/core/theme/app_theme.dart';
import 'package:argos/domain/models/media_info.dart';
import 'package:argos/domain/models/stream_option.dart';
import 'package:argos/presentation/widgets/download_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const fullHd = StreamOption(label: 'Full HD (1080p)', extension: 'mp4', height: 1080, filesize: 24 * 1024 * 1024);
  const hd = StreamOption(label: 'HD (720p)', extension: 'mp4', height: 720, filesize: 17 * 512 * 1024);
  const m4a = StreamOption(
    label: 'M4A',
    extension: 'm4a',
    filesize: 3 * 1024 * 1024,
    note: 'Recomendado',
    isAudioOnly: true,
  );
  const mp3 = StreamOption(label: 'MP3', extension: 'mp3', isAudioOnly: true);

  Future<List<StreamOption>> open(WidgetTester tester, {List<StreamOption> videoOptions = const [fullHd, hd]}) async {
    final chosen = <StreamOption>[];
    final info = MediaInfo(url: 'url', title: 'Video', videoOptions: videoOptions, audioOptions: const [mp3, m4a]);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDownloadSheet(context, info: info, onSelected: chosen.add),
            child: const Text('Abrir descargas'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Abrir descargas'));
    await tester.pumpAndSettle();
    return chosen;
  }

  testWidgets('las resoluciones forman dos columnas y elegir una espera la confirmación', (tester) async {
    final chosen = await open(tester);
    expect(tester.getTopLeft(find.text('1080p')).dy, tester.getTopLeft(find.text('720p')).dy);
    expect(find.text('Descargar video · 24 MB'), findsOneWidget);

    await tester.tap(find.text('720p'));
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
    expect(find.text('Descargar video · 8,5 MB'), findsOneWidget);

    await tester.tap(find.text('Descargar video · 8,5 MB'));
    await tester.pumpAndSettle();
    expect(chosen, [hd]);
  });

  testWidgets('cada modo recuerda su selección y cerrar la hoja no descarga', (tester) async {
    final chosen = await open(tester);
    await tester.tap(find.text('720p'));
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    expect(find.text('Descargar audio · 3,0 MB'), findsOneWidget);
    await tester.tap(find.text('MP3'));
    await tester.tap(find.text('Video'));
    await tester.pumpAndSettle();
    expect(find.text('Descargar video · 8,5 MB'), findsOneWidget);
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    expect(find.text('Descargar audio'), findsOneWidget);

    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
  });

  testWidgets('si solo hay audio abre ese modo y permite confirmar', (tester) async {
    final chosen = await open(tester, videoOptions: const []);
    expect(find.text('Descargar audio · 3,0 MB'), findsOneWidget);

    await tester.tap(find.text('Descargar audio · 3,0 MB'));
    await tester.pumpAndSettle();
    expect(chosen, [m4a]);
  });

  testWidgets('con poco alto se puede desplazar la cuadrícula y confirmar la última opción', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(560, 280);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final options = [
      fullHd,
      hd,
      for (final height in [480, 360, 240, 144]) StreamOption(label: '${height}p', extension: 'mp4', height: height),
    ];
    final chosen = await open(tester, videoOptions: options);

    await tester.ensureVisible(find.text('144p'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('144p'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descargar video'));
    await tester.pumpAndSettle();
    expect(chosen, [options.last]);
  });
}
