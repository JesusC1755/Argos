import 'package:argos/domain/models/download_destination.dart';
import 'package:argos/domain/models/stream_option.dart';
import 'package:argos/presentation/controllers/download_folders_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('io.github.jesusc1755.argos/folder_picker');
  var accessible = true;

  setUp(() {
    accessible = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      return switch (call.method) {
        'getDefaultDestination' => '/storage/emulated/0/Download',
        'checkTreeAccess' => accessible,
        _ => null,
      };
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

  const custom = DownloadDestination(displayPath: 'SD/Videos', treeUri: 'content://tree/sd');

  test('por defecto usa Download/Argos/Video y Download/Argos/Audio', () async {
    SharedPreferences.setMockInitialValues({});
    final folders = DownloadFoldersController();
    expect(await folders.load(), isEmpty);
    expect(folders.of(StreamType.video)!.displayPath, '/storage/emulated/0/Download/Argos/Video');
    expect(folders.of(StreamType.video)!.subdir, 'Argos/Video');
    expect(folders.of(StreamType.audioOnly)!.subdir, 'Argos/Audio');
    expect(folders.isDefault(StreamType.video), isTrue);
  });

  test('una carpeta guardada sin acceso vuelve a la predeterminada y se avisa', () async {
    accessible = false;
    SharedPreferences.setMockInitialValues({'download_destination_audio': custom.toJson()});
    final folders = DownloadFoldersController();
    expect(await folders.load(), [custom.displayPath]);
    expect(folders.isDefault(StreamType.audioOnly), isTrue);
  });

  test('restablecer vuelve a la predeterminada y borra la preferencia', () async {
    SharedPreferences.setMockInitialValues({'download_destination_video': custom.toJson()});
    final folders = DownloadFoldersController();
    await folders.load();
    expect(folders.of(StreamType.video), custom);
    expect(folders.isDefault(StreamType.video), isFalse);
    await folders.reset(StreamType.video);
    expect(folders.isDefault(StreamType.video), isTrue);
    expect((await SharedPreferences.getInstance()).containsKey('download_destination_video'), isFalse);
  });
}
