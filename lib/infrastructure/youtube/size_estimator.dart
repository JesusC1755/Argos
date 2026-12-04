/// Peso de un archivo: exacto si YouTube lo informa, o aproximado (bitrate × duración).
typedef EstimatedSize = ({int bytes, bool approx});

/// Calcula cuánto pesará cada opción de descarga a partir de los formatos del análisis.
class SizeEstimator {
  /// LAME V0 ronda los 245 kbps.
  static const int mp3Kbps = 245;

  /// Bitrate de Opus al convertir (`MediaTools.kt`).
  static const int opusKbps = 128;

  /// FLAC de audio con pérdida decodificado: orientativo.
  static const int flacKbps = 900;

  final List<Map> _formats;
  final int? _duration;

  SizeEstimator(this._formats, this._duration);

  EstimatedSize? sizeOf(Map f) {
    final exact = (f['filesize'] as num?)?.toInt();
    if (exact != null && exact > 0) return (bytes: exact, approx: false);
    final tbr = f['tbr'] as num?;
    if (tbr == null || tbr <= 0) return null;
    return atBitrate(tbr);
  }

  /// [kbps] × duración. Null si no se conoce la duración.
  EstimatedSize? atBitrate(num kbps) {
    final duration = _duration;
    if (duration == null || duration <= 0) return null;
    return (bytes: (kbps * 1000 / 8 * duration).round(), approx: true);
  }

  /// La pista de audio que se descarga: AAC, la original si el video está doblado y la de
  /// mayor bitrate (igual que `DownloadService.download`).
  EstimatedSize? bestAudio() {
    final audios = _formats.where(_isAac).toList()
      ..sort((a, b) {
        final byDefault = _isDefaultTrack(b).compareTo(_isDefaultTrack(a));
        return byDefault != 0 ? byDefault : _tbr(b).compareTo(_tbr(a));
      });
    return audios.isEmpty ? null : sizeOf(audios.first);
  }

  /// Video de una resolución (el de mayor bitrate) más la pista de audio.
  EstimatedSize? video(List<Map> candidates) {
    if (candidates.isEmpty) return null;
    final best = ([...candidates]..sort((a, b) => _tbr(b).compareTo(_tbr(a)))).first;
    final videoSize = sizeOf(best);
    final audioSize = bestAudio();
    if (videoSize == null || audioSize == null) return null;
    return (bytes: videoSize.bytes + audioSize.bytes, approx: videoSize.approx || audioSize.approx);
  }

  static bool _isAac(Map f) => f['vcodec'] == 'none' && '${f['acodec']}'.startsWith('mp4a');
  static int _isDefaultTrack(Map f) => f['audio_is_default'] == false ? 0 : 1;
  static num _tbr(Map f) => (f['tbr'] as num?) ?? 0;
}
