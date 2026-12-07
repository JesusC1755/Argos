import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/client_config.dart';

void main() {
  final config = ClientConfig.read();

  group('lee YouTubeClients.kt de verdad', () {
    test('los tres clientes con su id y su versión', () {
      expect(config.constants(YouTubeClient.web)['ID'], '1');
      expect(config.constants(YouTubeClient.iosProducer)['ID'], '92');
      expect(config.constants(YouTubeClient.ios)['ID'], '5');
      for (final client in YouTubeClient.values) {
        expect(config.constants(client)['VERSION'], matches(RegExp(r'^\d+(\.\d+)+$')), reason: client.kotlinName);
      }
    });

    test('los clientes de iOS traen modelo y sistema; el web no', () {
      expect(config.constants(YouTubeClient.ios)['DEVICE_MODEL'], 'iPhone16,2');
      expect(config.constants(YouTubeClient.iosProducer)['OS_VERSION'], startsWith('18.'));
      expect(config.constants(YouTubeClient.web).containsKey('DEVICE_MODEL'), isFalse);
    });

    test('el user agent sale igual que en Kotlin', () {
      final version = config.constants(YouTubeClient.ios)['VERSION'];
      expect(config.userAgent(YouTubeClient.ios), 'com.google.ios.youtube/$version (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)');
      final producer = config.constants(YouTubeClient.iosProducer)['VERSION'];
      expect(config.userAgent(YouTubeClient.iosProducer), 'com.google.ios.youtubeproducer/$producer (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)');
      expect(config.userAgent(YouTubeClient.web), startsWith('Mozilla/5.0'));
    });
  });

  group('withChanges', () {
    test('cambia solo la constante pedida del cliente pedido', () {
      final updated = config.withChanges(YouTubeClient.ios, {'VERSION': '99.1.2'});
      expect(updated.constants(YouTubeClient.ios)['VERSION'], '99.1.2');
      expect(updated.constants(YouTubeClient.iosProducer)['VERSION'], config.constants(YouTubeClient.iosProducer)['VERSION']);
      expect(updated.constants(YouTubeClient.web)['VERSION'], config.constants(YouTubeClient.web)['VERSION']);
      expect(updated.constants(YouTubeClient.ios)['ID'], '5');
    });

    test('el resto del archivo queda igual, línea por línea', () {
      final updated = config.withChanges(YouTubeClient.web, {'VERSION': '2.20300101.00.00'});
      final before = config.source.split('\n');
      final after = updated.source.split('\n');
      expect(after.length, before.length);
      final changed = [for (var i = 0; i < before.length; i++) if (before[i] != after[i]) after[i]];
      expect(changed, ['        const val VERSION = "2.20300101.00.00"']);
    });

    test('el user agent sigue la versión nueva', () {
      final updated = config.withChanges(YouTubeClient.ios, {'VERSION': '30.0.1'});
      expect(updated.userAgent(YouTubeClient.ios), contains('com.google.ios.youtube/30.0.1 '));
    });

    test('rechaza valores que no sean versiones, ids o modelos', () {
      for (final bad in ['https://malo.example/x', '1.0"; evil', 'x', '', '1.2 3']) {
        expect(() => config.withChanges(YouTubeClient.ios, {'VERSION': bad}), throwsFormatException, reason: bad);
      }
      expect(() => config.withChanges(YouTubeClient.ios, {'ID': '12a'}), throwsFormatException);
      expect(() => config.withChanges(YouTubeClient.ios, {'DEVICE_MODEL': 'a b'}), throwsFormatException);
    });

    test('rechaza constantes que no se pueden cambiar o que el cliente no tiene', () {
      expect(() => config.withChanges(YouTubeClient.ios, {'USER_AGENT': '1.0'}), throwsFormatException);
      expect(() => config.withChanges(YouTubeClient.web, {'DEVICE_MODEL': 'iPhone16,2'}), throwsFormatException);
    });
  });

  test('un archivo con otra forma se rechaza con un mensaje claro', () {
    expect(() => ClientConfig('object YouTubeClients {}').constants(YouTubeClient.web), throwsFormatException);
    final broken = ClientConfig('object YouTubeClients {\n    object Web {\n        const val NAME = "WEB"\n    }\n}\n');
    expect(() => broken.constants(YouTubeClient.web), throwsFormatException);
  });
}
