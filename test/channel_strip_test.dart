import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/presentation/widgets/channel_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = ChannelInfo(id: 'A', name: 'Canal A');
const _b = ChannelInfo(id: 'B', name: 'Canal B');

void main() {
  Future<({List<ChannelInfo> selected, List<int> showAll})> pump(WidgetTester tester, {List<ChannelInfo> channels = const [_a, _b]}) async {
    final selected = <ChannelInfo>[];
    final showAll = <int>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChannelStrip(
          channels: channels,
          selectedId: null,
          hasNew: (id) => id == 'A',
          onSelected: selected.add,
          onShowAll: () => showAll.add(1),
        ),
      ),
    ));
    return (selected: selected, showAll: showAll);
  }

  testWidgets('enseña cada canal y el acceso Todos con su icono', (tester) async {
    await pump(tester);
    expect(find.text('Canal A'), findsOneWidget);
    expect(find.text('Canal B'), findsOneWidget);
    expect(find.text('Todos'), findsOneWidget);
    expect(find.byIcon(Icons.apps_rounded), findsOneWidget);
  });

  testWidgets('tocar Todos abre la lista completa y tocar un canal lo elige', (tester) async {
    final calls = await pump(tester);
    await tester.tap(find.text('Todos'));
    await tester.tap(find.text('Canal B'));
    expect(calls.showAll, [1]);
    expect(calls.selected, [_b]);
  });

  testWidgets('con muchos canales Todos sigue visible a la derecha', (tester) async {
    final many = [for (var i = 0; i < 40; i++) ChannelInfo(id: 'C$i', name: 'Canal $i')];
    await pump(tester, channels: many);
    expect(find.text('Todos'), findsOneWidget);
    expect(tester.getTopRight(find.text('Todos')).dx, lessThanOrEqualTo(tester.view.physicalSize.width / tester.view.devicePixelRatio));
  });
}
