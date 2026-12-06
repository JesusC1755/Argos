import 'package:argos/presentation/controllers/related_videos_controller.dart';
import 'package:argos/presentation/widgets/related_filter_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<RelatedFilter>> pump(WidgetTester tester, {required List<RelatedFilter> filters, RelatedFilter selected = RelatedFilter.all}) async {
    final tapped = <RelatedFilter>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RelatedFilterBar(filters: filters, selected: selected, channelName: 'Rick Astley', onSelected: tapped.add),
      ),
    ));
    return tapped;
  }

  testWidgets('muestra un chip por filtro, con el nombre del canal', (tester) async {
    await pump(tester, filters: RelatedFilter.values);
    expect(find.text('Todos'), findsOneWidget);
    expect(find.text('De tus suscripciones'), findsOneWidget);
    expect(find.text('De Rick Astley'), findsOneWidget);
  });

  testWidgets('marca el elegido y avisa al tocar otro', (tester) async {
    final tapped = await pump(tester, filters: RelatedFilter.values, selected: RelatedFilter.subscribed);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'De tus suscripciones')).selected, isTrue);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Todos')).selected, isFalse);

    await tester.tap(find.text('De Rick Astley'));
    expect(tapped, [RelatedFilter.sameChannel]);
  });
}
