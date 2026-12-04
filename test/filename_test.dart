import 'package:argos/core/utils/text_sanitizer.dart';
import 'package:argos/domain/models/stream_option.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StreamOption.fileTag', () {
    test('video usa la altura; audio, su etiqueta', () {
      expect(const StreamOption(label: 'Full HD (1080p)', extension: 'mp4', height: 1080).fileTag, '1080p');
      expect(const StreamOption(label: 'MP3', extension: 'mp3', isAudioOnly: true).fileTag, 'MP3');
      expect(const StreamOption(label: '', extension: 'm4a', isAudioOnly: true).fileTag, 'M4A');
    });
  });

  group('text_sanitizer', () {
    test('sanitizeFilename quita caracteres reservados y emojis', () {
      final name = sanitizeFilename('Video: ¡Prueba! / \\ * ? < > | 🔥 100% . ');
      for (final bad in [':', '/', '\\', '*', '?', '<', '>', '|', '🔥']) {
        expect(name, isNot(contains(bad)));
      }
      expect(name.endsWith('.') || name.endsWith(' '), isFalse);
      expect(sanitizeFilename('???'), '___');
      expect(sanitizeFilename('🔥'), 'video');
    });

    test('sanitizeTitle quita hashtags, emojis y sufijo de canal', () {
      expect(sanitizeTitle('Mi canción 🔥 #shorts #music | Canal'), 'Mi canción');
      expect(sanitizeTitle('#solo'), '#solo');
    });
  });
}
