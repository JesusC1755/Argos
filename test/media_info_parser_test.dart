import 'package:argos/domain/models/media_info.dart';
import 'package:argos/infrastructure/youtube/media_info_parser.dart';
import 'package:flutter_test/flutter_test.dart';

const mb = 1024 * 1024;

Map<String, dynamic> _video(String id, int w, int h, String vcodec, {int? size, num? tbr}) => {
      'format_id': id,
      'width': w,
      'height': h,
      'vcodec': vcodec,
      'acodec': 'none',
      if (size != null) 'filesize': size,
      if (tbr != null) 'tbr': tbr,
    };

Map<String, dynamic> _audio(String id, String acodec, {int? size, num? tbr, bool? isDefault}) => {
      'format_id': id,
      'vcodec': 'none',
      'acodec': acodec,
      if (size != null) 'filesize': size,
      if (tbr != null) 'tbr': tbr,
      if (isDefault != null) 'audio_is_default': isDefault,
    };

MediaInfo mediaInfoFor(Map<String, dynamic> json) => MediaInfoParser.parse(json, 'https://youtu.be/x');

void main() {
  final youtube = {
    'title': 'Video de prueba',
    'uploader': 'Canal',
    'duration': 232.4,
    'formats': [
      _audio('140', 'mp4a.40.2'),
      _video('597', 128, 72, 'avc1.4d400b'),
      _video('160', 256, 144, 'avc1.4d400c'),
      _video('134', 640, 360, 'avc1.4d401e'),
      _video('136', 1280, 720, 'avc1.64001f'),
      _video('137', 1920, 1080, 'avc1.640028'),
      _video('271', 2560, 1440, 'vp9'),
      _video('401', 3840, 2160, 'av01.0.12M.08'),
    ],
  };

  List<int?> heights(Map<String, dynamic> json) => mediaInfoFor(json).videoOptions.map((o) => o.height).toList();

  group('calidades', () {
    test('solo H.264 hasta 1080p y sin el 72p residual', () {
      expect(heights(youtube), [1080, 720, 360, 144]);
    });

    test('conserva 72p si es la única resolución', () {
      expect(heights({'formats': [_video('597', 128, 72, 'avc1.4d400b')]}), [72]);
    });

    test('videos verticales usan el lado menor (1080x1920 → 1080p)', () {
      expect(heights({'formats': [_video('v', 1080, 1920, 'avc1.640028')]}), [1080]);
    });

    test('lee título, autor, duración y los cuatro formatos de audio', () {
      final info = mediaInfoFor(youtube);
      expect(info.title, 'Video de prueba');
      expect(info.uploader, 'Canal');
      expect(info.durationSeconds, 232);
      expect(info.audioOptions.map((o) => o.extension), ['m4a', 'mp3', 'opus', 'flac']);
    });
  });

  group('peso de cada opción', () {
    final info = mediaInfoFor({
      'title': 'Pesos',
      'duration': 200,
      'formats': [
        _audio('140', 'mp4a.40.2', size: 3 * mb, tbr: 128),
        _audio('141', 'mp4a.40.2', size: 9 * mb, tbr: 256, isDefault: false),
        _video('137', 1920, 1080, 'avc1.640028', size: 60 * mb),
        _video('136', 1280, 720, 'avc1.4d401f', tbr: 1000),
        _video('135', 854, 480, 'avc1.4d401e'),
      ],
    });

    test('video exacto: pista de video + audio AAC original', () {
      final option = info.videoOptions.firstWhere((o) => o.height == 1080);
      expect(option.filesize, 63 * mb);
      expect(option.filesizeIsApprox, isFalse);
    });

    test('sin tamaño se estima con el bitrate y la duración', () {
      final option = info.videoOptions.firstWhere((o) => o.height == 720);
      expect(option.filesize, 1000 * 1000 ~/ 8 * 200 + 3 * mb);
      expect(option.filesizeIsApprox, isTrue);
    });

    test('sin tamaño ni bitrate no se muestra peso', () {
      expect(info.videoOptions.firstWhere((o) => o.height == 480).filesize, isNull);
    });

    test('audio: M4A exacto; MP3, Opus y FLAC estimados por duración', () {
      audioOf(String ext) => info.audioOptions.firstWhere((o) => o.extension == ext);
      expect(audioOf('m4a').filesize, 3 * mb);
      expect(audioOf('mp3').filesize, 245 * 1000 ~/ 8 * 200);
      expect(audioOf('opus').filesize, 128 * 1000 ~/ 8 * 200);
      expect(audioOf('flac').filesizeIsApprox, isTrue);
    });
  });
}
