import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/logging/app_logger.dart';

enum VideoPageSection { details, firstComments }

/// Respuestas ya leídas de la pantalla del video. Se guardan hasta tres horas desde su consulta.
class VideoPageCache {
  static const _table = 'video_page_cache';
  static const _lifetime = Duration(hours: 3);
  static const _maxEntries = 60;

  final Database _db;
  final DateTime Function() _now;

  VideoPageCache(this._db, {DateTime Function() now = DateTime.now}) : _now = now;

  Future<Map<String, dynamic>?> read(String videoId, VideoPageSection section) async {
    try {
      final rows = await _db.query(
        _table,
        columns: ['payload'],
        where: 'video_id = ? AND section = ? AND fetched_at > ?',
        whereArgs: [videoId, section.name, _now().subtract(_lifetime).millisecondsSinceEpoch],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return jsonDecode(rows.single['payload'] as String) as Map<String, dynamic>;
    } catch (error, stack) {
      talker.warning('No se pudo leer la caché de ${section.name}', error, stack);
      return null;
    }
  }

  Future<void> write(String videoId, VideoPageSection section, Map<String, dynamic> payload) async {
    try {
      final now = _now();
      await _db.transaction((txn) async {
        await txn.insert(
          _table,
          {
            'video_id': videoId,
            'section': section.name,
            'payload': jsonEncode(payload),
            'fetched_at': now.millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.rawDelete('''
          DELETE FROM $_table WHERE fetched_at <= ? OR rowid IN (
            SELECT rowid FROM $_table ORDER BY fetched_at DESC, rowid DESC LIMIT -1 OFFSET ?
          )''', [now.subtract(_lifetime).millisecondsSinceEpoch, _maxEntries]);
      });
    } catch (error, stack) {
      talker.warning('No se pudo guardar la caché de ${section.name}', error, stack);
    }
  }
}
