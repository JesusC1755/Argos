import 'package:argos/core/utils/youtube_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('YouTubeUrl.validate', () {
    test('rechaza entradas vacías, texto y otros sitios', () {
      expect(YouTubeUrl.validate(null).isValid, isFalse);
      expect(YouTubeUrl.validate('  ').isValid, isFalse);
      expect(YouTubeUrl.validate('hola mundo').errorMessage, contains('no es una dirección web válida'));
      expect(YouTubeUrl.validate('https://www.tiktok.com/@a/video/123').errorMessage, contains('no es de YouTube'));
    });

    test('extrae el enlace del texto compartido', () {
      final res = YouTubeUrl.validate('Mira esto: https://youtu.be/dQw4w9WgXcQ?si=abc fin');
      expect(res.cleanUrl, 'https://youtu.be/dQw4w9WgXcQ');
    });

    test('limpia watch?v= y conserva el minuto', () {
      expect(
        YouTubeUrl.validate('https://www.youtube.com/watch?v=dQw4w9WgXcQ&si=1&feature=share&list=RD').cleanUrl,
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      );
      expect(
        YouTubeUrl.validate('https://m.youtube.com/watch?v=dQw4w9WgXcQ&t=30').cleanUrl,
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=30',
      );
      expect(YouTubeUrl.validate('https://youtu.be/dQw4w9WgXcQ?t=5').cleanUrl, 'https://youtu.be/dQw4w9WgXcQ?t=5');
    });

    test('acepta Shorts, live y music.youtube.com', () {
      expect(YouTubeUrl.validate('https://www.youtube.com/shorts/3i_e1G-0h40').cleanUrl,
          'https://www.youtube.com/shorts/3i_e1G-0h40');
      expect(YouTubeUrl.validate('https://www.youtube.com/live/dQw4w9WgXcQ').cleanUrl,
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
      expect(YouTubeUrl.validate('https://music.youtube.com/watch?v=dQw4w9WgXcQ').isValid, isTrue);
    });

    test('rechaza home, canales, listas y watch sin video', () {
      expect(YouTubeUrl.validate('https://www.youtube.com/').errorMessage, contains('página principal'));
      expect(YouTubeUrl.validate('https://www.youtube.com/@FlutterDev').errorMessage, contains('canal o perfil'));
      expect(YouTubeUrl.validate('https://www.youtube.com/playlist?list=PL1').errorMessage, contains('lista'));
      expect(YouTubeUrl.validate('https://www.youtube.com/watch').errorMessage, contains('?v='));
    });
  });
}
