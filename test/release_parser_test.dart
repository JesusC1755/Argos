import 'package:argos/infrastructure/github/release_parser.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _asset(String name, {int size = 100}) =>
    {'name': name, 'size': size, 'browser_download_url': 'https://github.com/x/releases/download/v0.2.0/$name'};

Map<String, dynamic> _release({List<Map<String, dynamic>>? assets, String tag = 'v0.2.0'}) => {
      'tag_name': tag,
      'name': 'Argos 0.2.0',
      'body': '  Notas de la versión.  ',
      'assets': assets ??
          [
            _asset('Argos-0.2.0-Linux-x64.tar.gz'),
            _asset('Argos-0.2.0-Android-arm64.apk', size: 20971520),
            _asset('SHA256SUMS.txt'),
          ],
    };

void main() {
  group('ReleaseParser.parse', () {
    test('elige el APK arm64 y las sumas e ignora el resto', () {
      final release = ReleaseParser.parse(_release())!;
      expect(release.version.toString(), '0.2.0');
      expect(release.name, 'Argos 0.2.0');
      expect(release.notes, 'Notas de la versión.');
      expect(release.apkName, 'Argos-0.2.0-Android-arm64.apk');
      expect(release.apkUrl, endsWith('/Argos-0.2.0-Android-arm64.apk'));
      expect(release.apkSize, 20971520);
      expect(release.sumsUrl, endsWith('/SHA256SUMS.txt'));
    });

    test('sin sumas el release sigue siendo válido', () {
      final release = ReleaseParser.parse(_release(assets: [_asset('Argos-0.2.0-Android-arm64.apk')]))!;
      expect(release.sumsUrl, isNull);
    });

    test('sin APK compatible o con una etiqueta que no es versión da null', () {
      expect(ReleaseParser.parse(_release(assets: [_asset('SHA256SUMS.txt')])), isNull);
      expect(ReleaseParser.parse(_release(tag: 'nightly')), isNull);
      expect(ReleaseParser.parse({}), isNull);
    });

    test('sin nombre usa Argos y la versión', () {
      final json = _release()..['name'] = '';
      expect(ReleaseParser.parse(json)!.name, 'Argos 0.2.0');
    });
  });

  group('ReleaseParser.sha256For', () {
    final hash = 'a' * 64;
    final other = 'b' * 64;

    test('encuentra la suma del archivo', () {
      final sums = '$other  Argos-0.2.0-Linux-x64.tar.gz\n$hash  Argos-0.2.0-Android-arm64.apk\n';
      expect(ReleaseParser.sha256For(sums, 'Argos-0.2.0-Android-arm64.apk'), hash);
    });

    test('acepta el asterisco del modo binario y los saltos de línea de Windows', () {
      expect(ReleaseParser.sha256For('${hash.toUpperCase()} *a.apk\r\n', 'a.apk'), hash);
    });

    test('devuelve null si el archivo no está', () {
      expect(ReleaseParser.sha256For('$hash  otro.apk\n', 'a.apk'), isNull);
      expect(ReleaseParser.sha256For('', 'a.apk'), isNull);
    });
  });
}
