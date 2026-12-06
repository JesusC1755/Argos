import '../../domain/models/channel_info.dart';

/// Lee el `suscripciones.csv` que da Google Takeout: una fila por canal con su id, su enlace y su
/// nombre. Se lee por posición (id, enlace, nombre), porque la cabecera cambia según el idioma
/// («Channel Id,Channel Url,Channel Title» o «ID del canal,URL del canal,Título del canal»).
class SubscriptionsCsvParser {
  static final RegExp _channelId = RegExp(r'^UC[A-Za-z0-9_-]{22}$');

  /// Los canales del archivo, sin repetidos. Lanza [FormatException] si no hay ninguno: el
  /// archivo no es el de suscripciones de Takeout.
  static List<ChannelInfo> parse(String csv) {
    final channels = <String, ChannelInfo>{};
    for (final row in _rows(csv)) {
      final id = row.isEmpty ? '' : row[0].trim();
      if (!_channelId.hasMatch(id)) continue;
      final name = row.length > 2 ? row[2].trim() : '';
      channels.putIfAbsent(id, () => ChannelInfo(id: id, name: name.isEmpty ? id : name));
    }
    if (channels.isEmpty) throw const FormatException('El archivo no tiene suscripciones de Google Takeout');
    return channels.values.toList();
  }

  /// Filas del CSV: campos separados por comas, con comillas opcionales (`""` es una comilla) que
  /// pueden contener comas y saltos de línea.
  static List<List<String>> _rows(String csv) {
    final text = csv.startsWith('﻿') ? csv.substring(1) : csv;
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var quoted = false;

    void endField() {
      row.add(field.toString());
      field.clear();
    }

    void endRow() {
      endField();
      rows.add(row);
      row = <String>[];
    }

    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (quoted) {
        if (char != '"') {
          field.write(char);
        } else if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else if (char == '"') {
        quoted = true;
      } else if (char == ',') {
        endField();
      } else if (char == '\n' || char == '\r') {
        if (char == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        endRow();
      } else {
        field.write(char);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) endRow();
    return rows;
  }
}
