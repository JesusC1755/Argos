import 'package:argos/core/theme/app_theme.dart';
import 'package:argos/presentation/widgets/channel_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    ChannelRow row, {
    double width = 390,
    TextScaler scaler = TextScaler.noScaling,
  }) {
    return tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark.copyWith(platform: TargetPlatform.android, visualDensity: VisualDensity.standard),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: scaler), child: child!),
      home: Scaffold(body: Center(child: SizedBox(width: width, child: row))),
    ));
  }

  testWidgets('el canal, la suscripción y los dos iconos caben en una fila y responden', (tester) async {
    final calls = <String>[];
    await pump(
      tester,
      ChannelRow(
        name: 'Damiano David',
        onOpen: () => calls.add('canal'),
        onToggleSubscription: () => calls.add('suscripción'),
        onDownload: () => calls.add('descargar'),
        onShare: () => calls.add('compartir'),
      ),
    );

    final channel = find.text('Damiano David');
    final subscribe = find.text('Suscribirse');
    final share = find.byTooltip('Compartir');
    final download = find.byTooltip('Descargar');
    expect(tester.getCenter(channel).dy, tester.getCenter(subscribe).dy);
    expect(tester.getCenter(subscribe).dy, tester.getCenter(download).dy);
    expect(tester.getCenter(share).dy, tester.getCenter(download).dy);
    expect(find.text('Compartir'), findsNothing);
    expect(find.text('Descargar'), findsNothing);
    await tester.tap(channel);
    await tester.tap(subscribe);
    await tester.tap(share);
    await tester.tap(download);
    expect(calls, ['canal', 'suscripción', 'compartir', 'descargar']);
  });

  testWidgets('Compartir está disponible mientras se prepara el video o hay una descarga', (tester) async {
    var shared = 0;
    await pump(tester, ChannelRow(name: 'Canal', onShare: () => shared++));
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.download_outlined)).onPressed, isNull);
    await tester.tap(find.byTooltip('Compartir'));

    await pump(
      tester,
      ChannelRow(name: 'Canal', isDownloading: true, onDownload: () {}, onShare: () => shared++),
      width: 320,
      scaler: const TextScaler.linear(2),
    );
    expect(tester.takeException(), isNull);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.downloading_rounded)).onPressed, isNull);
    await tester.tap(find.byTooltip('Compartir'));
    expect(shared, 2);
  });
}
