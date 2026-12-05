import 'package:sqflite/sqflite.dart';

/// Base de datos local (`argos.db`): suscripciones e historial de videos vistos.
class ArgosDatabase {
  static const String fileName = 'argos.db';

  /// Abre la base, creándola si hace falta. [path] solo se cambia en las pruebas.
  static Future<Database> open({String? path}) async {
    return openDatabase(
      path ?? '${await getDatabasesPath()}/$fileName',
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE subscriptions (
            channel_id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            avatar_url TEXT,
            subscribed_at INTEGER NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE watch_history (
            video_id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            channel TEXT NOT NULL,
            channel_id TEXT,
            duration_s INTEGER NOT NULL,
            thumbnail_url TEXT,
            position_s INTEGER NOT NULL,
            watched_at INTEGER NOT NULL
          )''');
      },
    );
  }
}
