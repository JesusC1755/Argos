import 'package:argos/core/utils/youtube_url.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  final summary = video('dQw4w9WgXcQ');

  test('el enlace para compartir es el corto youtu.be con el id del video', () {
    expect(summary.shareUrl, 'https://youtu.be/dQw4w9WgXcQ');
  });

  test('el enlace compartido es uno que Argos mismo reconoce como video', () {
    final result = YouTubeUrl.validate(summary.shareUrl);
    expect(result.isValid, isTrue);
  });
}
