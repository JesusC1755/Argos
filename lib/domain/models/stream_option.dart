enum StreamType { video, audioOnly }

class StreamOption {
  final String label; // Ej. "Full HD (1080p)", "MP3"
  final String extension; // "mp4", "mp3", "m4a", etc.
  final int? height;
  final int? filesize;

  /// El peso es una estimación (bitrate × duración), no el tamaño real.
  final bool filesizeIsApprox;
  final String? note;
  final bool isAudioOnly;

  const StreamOption({
    required this.label,
    required this.extension,
    this.height,
    this.filesize,
    this.filesizeIsApprox = false,
    this.note,
    this.isAudioOnly = false,
  });

  StreamType get type => isAudioOnly ? StreamType.audioOnly : StreamType.video;

  /// Etiqueta corta para el nombre del archivo: `1080p`, `MP3`, `M4A`.
  String get fileTag {
    if (!isAudioOnly && height != null && height! > 0) return '${height}p';
    final clean = label
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F\[\]]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isNotEmpty) return clean;
    return isAudioOnly ? extension.toUpperCase() : 'Video';
  }

  @override
  String toString() => label;
}
