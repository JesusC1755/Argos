import 'package:argos/domain/models/channel_info.dart';
import 'package:argos/presentation/widgets/channel_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _shakira = ChannelInfo(
  id: 'UC1',
  name: 'Shakira',
  handle: '@Shakira',
  subscribersText: '54,7 M de suscriptores',
  videoCountText: '659 vídeos',
);

Widget _card({ChannelInfo channel = _shakira, bool subscribed = false, VoidCallback? onToggle, VoidCallback? onOpen}) => MaterialApp(
      home: Scaffold(
        body: ChannelCard(channel: channel, subscribed: subscribed, onToggleSubscription: onToggle ?? () {}, onOpen: onOpen ?? () {}),
      ),
    );

void main() {
  testWidgets('muestra nombre, handle, suscriptores y videos', (tester) async {
    await tester.pumpWidget(_card());
    expect(find.text('Shakira'), findsOneWidget);
    expect(find.text('@Shakira'), findsOneWidget);
    expect(find.text('54,7 M de suscriptores · 659 vídeos'), findsOneWidget);
  });

  testWidgets('sin videos ni handle solo muestra lo que hay', (tester) async {
    await tester.pumpWidget(_card(channel: const ChannelInfo(id: 'UC2', name: 'Luisito', subscribersText: '46,1 M de suscriptores')));
    expect(find.text('46,1 M de suscriptores'), findsOneWidget);
    expect(find.textContaining('@'), findsNothing);
  });

  testWidgets('sin suscribir ofrece Suscribirse y Ver canal, y nada más', (tester) async {
    await tester.pumpWidget(_card());
    expect(find.text('Suscribirse'), findsOneWidget);
    expect(find.text('Ver canal'), findsOneWidget);
    expect(find.text('Suscrito'), findsNothing);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
  });

  testWidgets('suscrito muestra Suscrito en lugar de Suscribirse', (tester) async {
    await tester.pumpWidget(_card(subscribed: true));
    expect(find.text('Suscrito'), findsOneWidget);
    expect(find.text('Suscribirse'), findsNothing);
  });

  testWidgets('los botones avisan y tocar el nombre abre el canal', (tester) async {
    var toggled = 0;
    var opened = 0;
    await tester.pumpWidget(_card(onToggle: () => toggled++, onOpen: () => opened++));
    await tester.tap(find.text('Suscribirse'));
    await tester.tap(find.text('Ver canal'));
    await tester.tap(find.text('Shakira'));
    expect(toggled, 1);
    expect(opened, 2);
  });
}
