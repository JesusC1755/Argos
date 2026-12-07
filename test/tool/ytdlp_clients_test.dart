import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/client_config.dart';
import '../../tool/src/ytdlp_clients.dart';

void main() {
  final upstream = YtDlpClients.parse(File('test/fixtures/ytdlp_base_clients.py').readAsStringSync());

  test('lee los tres clientes con sus datos', () {
    expect(upstream[YouTubeClient.web], {'VERSION': '2.20260708.00.00', 'ID': '1'});
    expect(upstream[YouTubeClient.ios], {
      'VERSION': '21.26.4',
      'DEVICE_MODEL': 'iPhone16,2',
      'OS_VERSION': '18.3.2.22D82',
      'ID': '5',
    });
    expect(upstream[YouTubeClient.iosProducer]!['ID'], '92');
  });

  test('no mezcla clientes parecidos: web_safari y visionos no cuentan', () {
    expect(upstream[YouTubeClient.ios]!['VERSION'], isNot('1.02'));
    expect(upstream[YouTubeClient.web]!['VERSION'], '2.20260708.00.00');
  });

  test('si falta un cliente o su versión avisa', () {
    expect(() => YtDlpClients.parse("INNERTUBE_CLIENTS = {\n    'web': {\n        'x': 1,\n    },\n}\n"), throwsFormatException);
    final withoutVersion = File('test/fixtures/ytdlp_base_clients.py').readAsStringSync().replaceAll("'clientVersion': '21.26.4',", '');
    expect(() => YtDlpClients.parse(withoutVersion), throwsFormatException);
  });

  group('differences y apply', () {
    final current = ClientConfig.read();

    test('propone solo lo que difiere y que Argos tiene', () {
      final changes = YtDlpClients.differences(current, upstream);
      for (final entry in changes.entries) {
        for (final key in entry.value.keys) {
          expect(current.constants(entry.key).containsKey(key), isTrue);
          expect(current.constants(entry.key)[key], isNot(entry.value[key]));
        }
      }
    });

    test('si ya coinciden no hay cambios', () {
      final aligned = YtDlpClients.apply(current, YtDlpClients.differences(current, upstream));
      expect(YtDlpClients.differences(aligned, upstream), isEmpty);
    });

    test('apply deja las versiones de yt-dlp en el archivo', () {
      final aligned = YtDlpClients.apply(current, YtDlpClients.differences(current, upstream));
      expect(aligned.constants(YouTubeClient.web)['VERSION'], '2.20260708.00.00');
      expect(aligned.constants(YouTubeClient.ios)['VERSION'], '21.26.4');
      expect(aligned.constants(YouTubeClient.iosProducer)['VERSION'], '0.147.945');
    });
  });
}
