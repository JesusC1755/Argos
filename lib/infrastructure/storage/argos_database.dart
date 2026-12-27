import 'package:sqflite/sqflite.dart';

/// Base de datos local (`argos.db`): suscripciones, historial y cachés de Inicio y del video.
class ArgosDatabase {
  static const String fileName = 'argos.db';

  /// Abre la base, creándola si hace falta. [path] solo se cambia en las pruebas.
  static Future<Database> open({String? path}) async {
    return openDatabase(
      path ?? '${await getDatabasesPath()}/$fileName',
      version: 3,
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
        await _createVideoPageCache(db);
        await _createHomeFeedCache(db);
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) await _createVideoPageCache(db);
        if (oldVersion < 3) await _createHomeFeedCache(db);
      },
    );
  }

  static Future<void> _createVideoPageCache(Database db) => db.execute('''
    CREATE TABLE video_page_cache (
      video_id TEXT NOT NULL,
      section TEXT NOT NULL,
      payload TEXT NOT NULL,
      fetched_at INTEGER NOT NULL,
      PRIMARY KEY (video_id, section)
    )''');

  static Future<void> _createHomeFeedCache(Database db) => db.execute('''
    CREATE TABLE home_feed_cache (
      position INTEGER PRIMARY KEY,
      refreshed_at INTEGER NOT NULL,
      video_id TEXT NOT NULL,
      title TEXT NOT NULL,
      channel TEXT NOT NULL,
      channel_id TEXT,
      duration_ms INTEGER NOT NULL,
      views_text TEXT,
      published_text TEXT,
      thumbnail_url TEXT
    )''');
}
