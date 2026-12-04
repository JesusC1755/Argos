import 'dart:convert';

/// Carpeta de destino de las descargas.
///
/// Los archivos se descargan en una carpeta privada de la app y luego se exportan. Si
/// [treeUri] es nulo se usa la carpeta pública `Download/` (MediaStore), o su subcarpeta
/// [subdir]; si no, se exporta a la carpeta elegida por SAF (`content://…`).
/// [displayPath] solo sirve para mostrarla al usuario.
class DownloadDestination {
  final String displayPath;
  final String? treeUri;
  final String? subdir;

  const DownloadDestination({required this.displayPath, this.treeUri, this.subdir});

  String toJson() => jsonEncode({
        'displayPath': displayPath,
        if (treeUri != null) 'treeUri': treeUri,
        if (subdir != null) 'subdir': subdir,
      });

  static DownloadDestination? fromJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      final path = map['displayPath'];
      if (path is! String || path.isEmpty) return null;
      final uri = map['treeUri'];
      final subdir = map['subdir'];
      return DownloadDestination(
        displayPath: path,
        treeUri: uri is String ? uri : null,
        subdir: subdir is String ? subdir : null,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is DownloadDestination &&
      other.displayPath == displayPath &&
      other.treeUri == treeUri &&
      other.subdir == subdir;

  @override
  int get hashCode => Object.hash(displayPath, treeUri, subdir);
}
