import '../../core/logging/app_logger.dart';
import '../../core/utils/text_sanitizer.dart';
import '../../domain/models/media_info.dart';
import '../../domain/models/stream_option.dart';
import 'size_estimator.dart';

/// Convierte el JSON del análisis (`YouTubeExtractor.kt`) en un [MediaInfo] con las calidades
/// y formatos que se pueden descargar.
class MediaInfoParser {
  /// Mayor calidad ofrecida: H.264 hasta 1080p, que se une sin recodificar
  /// (por encima de 1080p YouTube solo entrega VP9/AV1).
  static const int maxVideoHeight = 1080;

  /// Por debajo de esta resolución YouTube a veces expone formatos residuales (72p) sin interés.
  static const int _minUsefulHeight = 144;

  static MediaInfo parse(Map<String, dynamic> json, String url, {bool fromCache = false}) {
    final title = sanitizeTitle(json['title']?.toString() ?? 'Sin título');
    final duration = (json['duration'] as num?)?.round();
    final formats = (json['formats'] as List? ?? const []).whereType<Map>().toList();
    final sizes = SizeEstimator(formats, duration);

    final videoOptions = _videoOptions(formats, sizes);
    talker.info('Análisis completado: "$title" (${videoOptions.length} calidades de video)');

    return MediaInfo(
      url: url,
      title: title,
      uploader: (json['uploader'] ?? json['channel'])?.toString(),
      thumbnailUrl: json['thumbnail']?.toString(),
      durationSeconds: duration,
      fromCache: fromCache,
      videoOptions: videoOptions,
      audioOptions: _audioOptions(sizes),
    );
  }

  static List<StreamOption> _videoOptions(List<Map> formats, SizeEstimator sizes) {
    final byHeight = <int, List<Map>>{};
    for (final f in formats) {
      if (!'${f['vcodec']}'.startsWith('avc1')) continue;
      final res = standardResolution(f);
      if (res != null && res <= maxVideoHeight) byHeight.putIfAbsent(res, () => []).add(f);
    }
    if (byHeight.keys.any((h) => h >= _minUsefulHeight)) {
      byHeight.removeWhere((h, _) => h < _minUsefulHeight);
    }

    final heights = byHeight.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final h in heights) _videoOption(h, sizes.video(byHeight[h]!)),
    ];
  }

  static StreamOption _videoOption(int height, EstimatedSize? size) => StreamOption(
        label: _videoLabel(height),
        extension: 'mp4',
        height: height,
        filesize: size?.bytes,
        filesizeIsApprox: size?.approx ?? false,
      );

  /// Resolución "estándar" de un formato: el lado menor (1080 en 1920x1080 y en 1080x1920).
  /// `DownloadService.download` elige la pista con el mismo criterio.
  static int? standardResolution(Map f) {
    final width = (f['width'] as num?)?.toInt() ?? 0;
    final height = (f['height'] as num?)?.toInt() ?? 0;
    if (width <= 0 || height <= 0) return null;
    return width < height ? width : height;
  }

  static String _videoLabel(int h) {
    if (h >= 1080) return 'Full HD (${h}p)';
    if (h >= 720) return 'HD (${h}p)';
    return '${h}p';
  }

  /// M4A es el AAC original, sin recodificar; MP3, Opus y FLAC se convierten en el teléfono.
  static List<StreamOption> _audioOptions(SizeEstimator sizes) {
    StreamOption audio(String label, String ext, String note, EstimatedSize? size) => StreamOption(
          label: label,
          extension: ext,
          note: note,
          filesize: size?.bytes,
          filesizeIsApprox: size?.approx ?? false,
          isAudioOnly: true,
        );
    return [
      audio('M4A', 'm4a', 'Recomendado', sizes.bestAudio()),
      audio('MP3', 'mp3', 'Compatible', sizes.atBitrate(SizeEstimator.mp3Kbps)),
      audio('Opus', 'opus', 'Ligero', sizes.atBitrate(SizeEstimator.opusKbps)),
      audio('FLAC', 'flac', 'Para edición', sizes.atBitrate(SizeEstimator.flacKbps)),
    ];
  }
}
