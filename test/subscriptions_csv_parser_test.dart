import 'dart:io';

import 'package:argos/infrastructure/takeout/subscriptions_csv_parser.dart';
import 'package:flutter_test/flutter_test.dart';

String _file(String name) => File('test/fixtures/$name').readAsStringSync();

void main() {
  test('lee el id y el nombre de cada canal del CSV en inglés', () {
    final channels = SubscriptionsCsvParser.parse(_file('takeout_subscriptions_en.csv'));
    expect(channels.map((c) => c.id), [
      'UCX6OQ3DkcsbYNE6H8uQQuVA',
      'UC-lHJZR3Gqxm24_Vd_AJ5Yw',
      'UCbCmjCuTUZos6Inko4u57UQ',
      'UCq-Fj5jknLsUf-MWSy4_brA',
    ]);
    expect(channels.first.name, 'MrBeast');
  });

  test('un nombre entre comillas conserva sus comas y comillas', () {
    final channels = SubscriptionsCsvParser.parse(_file('takeout_subscriptions_en.csv'));
    expect(channels[2].name, 'Cocomelon, "Nursery" Rhymes');
  });

  test('la cabecera en español, el BOM y los saltos CRLF no cambian el resultado', () {
    final channels = SubscriptionsCsvParser.parse(_file('takeout_subscriptions_es.csv'));
    expect(channels.map((c) => c.name), ['MrBeast', 'PewDiePie']);
  });

  test('sin cabecera y sin salto de línea final también vale', () {
    final channels = SubscriptionsCsvParser.parse('UCX6OQ3DkcsbYNE6H8uQQuVA,http://x,Uno');
    expect(channels.single.name, 'Uno');
  });

  test('un canal repetido solo cuenta una vez', () {
    const row = 'UCX6OQ3DkcsbYNE6H8uQQuVA,http://x,Uno\n';
    expect(SubscriptionsCsvParser.parse('$row$row'), hasLength(1));
  });

  test('sin nombre se usa el id', () {
    final channels = SubscriptionsCsvParser.parse('UCX6OQ3DkcsbYNE6H8uQQuVA,http://x,\nUCq-Fj5jknLsUf-MWSy4_brA\n');
    expect(channels.map((c) => c.name), ['UCX6OQ3DkcsbYNE6H8uQQuVA', 'UCq-Fj5jknLsUf-MWSy4_brA']);
  });

  test('un archivo que no es de Takeout lanza FormatException', () {
    expect(() => SubscriptionsCsvParser.parse(''), throwsFormatException);
    expect(() => SubscriptionsCsvParser.parse('nombre,edad\nAna,3\n'), throwsFormatException);
    expect(() => SubscriptionsCsvParser.parse('Channel Id,Channel Url,Channel Title\n'), throwsFormatException);
    expect(() => SubscriptionsCsvParser.parse('UCcorto,http://x,Uno'), throwsFormatException);
  });
}
