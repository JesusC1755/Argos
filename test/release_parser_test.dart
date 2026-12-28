import 'dart:convert';

import 'package:argos/domain/ports/app_updater_port.dart';
import 'package:argos/infrastructure/github/release_parser.dart';
import 'package:argos/infrastructure/native_app_updater.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _hash = 'a' * 64;

Map<String, dynamic> _asset(String name, {String? digest}) =>
    {'name': name, 'state': 'uploaded', if (digest != null) 'digest': digest};

Map<String, dynamic> _release({
  List<Map<String, dynamic>>? assets,
  String tag = 'v0.2.0',
  bool draft = false,
  bool prerelease = false,
}) =>
    {
      'tag_name': tag,
      'draft': draft,
      'prerelease': prerelease,
      'body': '  Notas de la versión.  ',
      'assets': assets ??
          [
            _asset('Argos-0.2.0-Linux-x64.tar.gz'),
            _asset('Argos-0.2.0-Android-arm64.apk', digest: 'sha256:${_hash.toUpperCase()}'),
            _asset('SHA256SUMS.txt'),
          ],
    };

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('io.github.jesusc1755.argos/updater');
  const progressChannel = MethodChannel('io.github.jesusc1755.argos/update_progress');
  final messenger = binding.defaultBinaryMessenger;

  group('ReleaseParser.parse', () {
    test('elige el APK arm64 y las sumas e ignora el resto', () {
      final release = ReleaseParser.parse(_release(), ['arm64-v8a'])!;
      expect(release.version.toString(), '0.2.0');
      expect(release.tag, 'v0.2.0');
      expect(release.notes, 'Notas de la versión.');
      expect(release.apk?.name, 'Argos-0.2.0-Android-arm64.apk');
      expect(release.apk?.sha256, _hash);
      expect(release.apk?.hasChecksums, isTrue);
    });

    test('respeta el orden de arquitecturas y admite un APK universal', () {
      final json = _release(assets: [
        _asset('Argos-0.2.0-Android-arm64.apk'),
        _asset('Argos-0.2.0-Android-x86_64.apk'),
        _asset('Argos-0.2.0-Android-universal.apk'),
      ]);
      expect(ReleaseParser.parse(json, ['x86_64', 'arm64-v8a'])?.apk?.name, endsWith('-x86_64.apk'));
      expect(ReleaseParser.parse(json, ['armeabi-v7a'])?.apk?.name, endsWith('-universal.apk'));
    });

    test('conserva los datos del release aunque sus APK no coincidan con la versión o el teléfono', () {
      final release = ReleaseParser.parse(
        _release(assets: [_asset('Argos-0.1.0-Android-arm64.apk'), _asset('Argos-0.2.0-Android-x86_64.apk')]),
        ['arm64-v8a'],
      );
      expect(release?.notes, 'Notas de la versión.');
      expect(release?.apk, isNull);
    });

    test('ignora borradores, versiones preliminares y etiquetas que no son versiones estables', () {
      const abis = ['arm64-v8a'];
      expect(ReleaseParser.parse(_release(draft: true), abis), isNull);
      expect(ReleaseParser.parse(_release(prerelease: true), abis), isNull);
      expect(ReleaseParser.parse(_release(tag: 'v0.2.0-beta'), abis), isNull);
      expect(ReleaseParser.parse({}, abis), isNull);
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

  group('NativeAppUpdater', () {
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(progressChannel, null);
    });

    test('busca en varias páginas y conserva la versión estable más alta', () async {
      final pages = <int>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'supportedAbis') return ['arm64-v8a'];
        expect(call.method, 'releasePage');
        final page = call.arguments['page'] as int;
        expect(call.arguments['size'], 100);
        pages.add(page);
        return jsonEncode(page == 1
            ? [_release(), ...List.filled(99, {})]
            : [_release(tag: 'v0.10.0', assets: []), _release(tag: 'v1.0.0', prerelease: true)]);
      });

      final latest = await NativeAppUpdater().latestRelease();
      expect(pages, [1, 2]);
      expect(latest?.version.toString(), '0.10.0');
      expect(latest?.apk, isNull);
    });

    test('pide verificar solo el APK seleccionado y usa la suma publicada', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(progressChannel, (_) async => null);
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'fetchChecksums') {
          expect(call.arguments, {'tag': 'v0.2.0'});
          return '${'b' * 64}  Otro.apk\n$_hash  Argos-0.2.0-Android-arm64.apk';
        }
        expect(call.method, 'installUpdate');
        expect(call.arguments, {
          'tag': 'v0.2.0',
          'version': '0.2.0',
          'apkName': 'Argos-0.2.0-Android-arm64.apk',
          'sha256': _hash,
        });
        return 'needsPermission';
      });
      final release = ReleaseParser.parse(
        _release(assets: [_asset('Argos-0.2.0-Android-arm64.apk'), _asset('SHA256SUMS.txt')]),
        ['arm64-v8a'],
      )!;
      final updater = NativeAppUpdater();
      expect(await updater.install(release, onProgress: (_) {}), InstallResult.needsPermission);
      final withDigest = ReleaseParser.parse(_release(), ['arm64-v8a'])!;
      await updater.install(withDigest, onProgress: (_) {});
      expect(calls, ['fetchChecksums', 'installUpdate', 'installUpdate']);
    });

    test('si falta la suma del APK seleccionado no invoca el instalador', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return '$_hash  Otro.apk';
      });
      final release = ReleaseParser.parse(
        _release(assets: [_asset('Argos-0.2.0-Android-arm64.apk'), _asset('SHA256SUMS.txt')]),
        ['arm64-v8a'],
      )!;

      await expectLater(NativeAppUpdater().install(release, onProgress: (_) {}), throwsA(isA<UpdateException>()));
      expect(calls, ['fetchChecksums']);
    });
  });
}
